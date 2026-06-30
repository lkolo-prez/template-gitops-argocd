# Architecture

`template-gitops-argocd` is the **single source of truth** for an Azure AKS cluster. There is
no application code here - only declarative Kubernetes manifests reconciled by **Argo CD**
using the **app-of-apps** pattern and **Kustomize** overlays.

## Sync flow (app-of-apps)

A single `root` Application is applied once. It points at `apps/`, which contains an
`ApplicationSet` (one child Application per environment) plus infrastructure Applications
(policies, network policies, secrets, observability). Negative `sync-wave` annotations ensure
admission controls and CRDs land **before** workloads.

```mermaid
flowchart TD
    subgraph Git["Git repo (this repo, branch: main)"]
        bootstrap["bootstrap/root-application.yaml<br/>(root app-of-apps)"]
        apps["apps/"]
        appset["apps/sample-api-appset.yaml<br/>(ApplicationSet)"]
        policyApp["apps/policy-application.yaml"]
        secApp["apps/secrets-application.yaml"]
        obsApp["apps/observability-application.yaml"]
        rolloutApp["apps/progressive-delivery-application.yaml"]
        overlays["overlays/{dev,staging,prod}"]
    end

    subgraph ArgoCD["Argo CD (namespace: argocd)"]
        root["Application: root<br/>(wave -1, project: infra)"]
        children["Generated Applications<br/>sample-api-{dev,staging,prod}"]
    end

    subgraph Cluster["AKS cluster"]
        kyverno["Kyverno ClusterPolicies<br/>(wave -5)"]
        netpol["NetworkPolicies<br/>(per namespace)"]
        eso["ExternalSecrets / Key Vault"]
        obs["ServiceMonitor + PrometheusRule"]
        workloads["sample-api Deployments<br/>(dev / staging / prod)"]
        rollout["Argo Rollout (canary)"]
    end

    bootstrap --> root
    root --> apps
    apps --> appset
    apps --> policyApp
    apps --> secApp
    apps --> obsApp
    apps --> rolloutApp

    appset --> children
    children --> overlays
    overlays --> workloads
    overlays --> netpol

    policyApp --> kyverno
    secApp --> eso
    obsApp --> obs
    rolloutApp --> rollout

    kyverno -. "admission gate" .-> workloads
    eso -. "injects Secret" .-> workloads
```

## Sync waves

| Wave | What | Why |
| ---- | ---- | --- |
| `-5` | Kyverno `ClusterPolicies` | Admission controls must exist before any workload is admitted. |
| `-1` | `root` Application | Bootstraps everything else. |
| `0`  | App workloads, network policies, secrets, observability | Reconciled once guardrails are in place. |

## Components

- **bootstrap/** - Argo CD install reference (HA), `AppProject`s (`platform`, `infra`), and the
  `root` Application.
- **apps/** - the `ApplicationSet` (per-env) and infra Applications.
- **base/ + overlays/** - the sample service; overlays pin image digests and per-env config and
  pull in the per-namespace NetworkPolicies.
- **policy/kyverno/** - cluster admission policies (signed images, restricted pods, registries,
  limits, probes, labels).
- **policy/network/** - default-deny + scoped allow NetworkPolicies, namespaced per overlay.
- **secrets/** - External Secrets Operator wiring to Azure Key Vault via workload identity.
- **observability/** - Prometheus Operator `ServiceMonitor` + `PrometheusRule` (SLOs + alerts).
- **progressive-delivery/** - Argo Rollouts canary + Prometheus analysis (example app).

## Security guardrails (defence in depth)

1. **Supply chain** - cosign keyless signature verification + registry allow-list (Kyverno),
   images by digest only.
2. **Workload hardening** - non-root, read-only root FS, dropped capabilities, seccomp
   RuntimeDefault, enforced by both Pod Security Admission (`restricted`) and Kyverno.
3. **Network** - default-deny ingress/egress per namespace; only DNS, ingress-controller, and
   explicit app egress are allowed.
4. **Secrets** - never in Git; pulled from Key Vault at runtime via workload identity.
5. **Policy-as-code in CI** - `kubeconform`, `kyverno test`, and `conftest` run on every PR
   (`.github/workflows/validate.yml`) so violations never merge.
