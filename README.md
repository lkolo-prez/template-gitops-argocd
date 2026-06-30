# template-gitops-argocd

[![OpenSSF Scorecard](https://api.securityscorecards.dev/projects/github.com/aircloud/template-gitops-argocd/badge)](https://securityscorecards.dev/viewer/?uri=github.com/aircloud/template-gitops-argocd)
[![Validate](https://github.com/aircloud/template-gitops-argocd/actions/workflows/validate.yml/badge.svg)](https://github.com/aircloud/template-gitops-argocd/actions/workflows/validate.yml)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-blue.svg)](./LICENSE)

> **GitOps source of truth** for Kubernetes (Azure AKS) using **Argo CD** with an
> app-of-apps pattern, **Kustomize** overlays, **Argo Rollouts** progressive delivery,
> **Kyverno** policy gating, **External Secrets Operator**, and full supply-chain controls.
>
> **Declarative. Signed. Policy-gated. Images referenced by digest, never by mutable tag.**

This is a **template repository**. The example organization, registry, and naming are
**placeholders you are expected to replace**:

| Placeholder | Example value | Replace with |
| --- | --- | --- |
| GitHub org | `aircloud` | your GitHub org |
| Container registry | `ghcr.io/aircloud` | your registry |
| Azure naming prefix | `aircloud` | your prefix |
| Sample service | `sample-api` | your service name |
| Cluster domain | `example.com` | your domain |
| Key Vault | `aircloud-kv` | your Azure Key Vault |

A global find/replace of `aircloud` and `example.com` is the fastest way to adopt this
template. See [`docs/ADOPTING.md`](docs/ADOPTING.md).

---

## Why this repo exists

In GitOps the Git repository is the **single source of truth** for the desired cluster
state. Argo CD continuously reconciles the live cluster against what is declared here.
Nothing is `kubectl apply`-ed by humans into production; every change flows through a
pull request, review, policy gate, and an automated sync.

```mermaid
flowchart LR
    Dev[Developer] -->|PR| Git[(Git: this repo)]
    Git -->|render-diff + validate CI| Review[Review + CODEOWNERS]
    Review -->|merge to main| Git
    Git -->|watch| Argo[Argo CD]
    Argo -->|app-of-apps| Apps[Child Applications]
    Apps -->|sync| AKS[(AKS cluster)]
    Kyverno[Kyverno admission] -->|verifyImages / restricted PSA| AKS
    AKS -->|status| Argo
```

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the full sync flow.

---

## Repository layout

```
.
├── bootstrap/             # Argo CD install ref, AppProjects, root app-of-apps Application
├── apps/                  # Application / ApplicationSet manifests for the sample service
├── base/                  # Kustomize base for the sample app (Deployment, Service, ...)
├── overlays/
│   ├── dev/               # Dev environment overlay
│   ├── staging/           # Staging environment overlay
│   └── prod/              # Production environment overlay (HPA, PDB, topology spread)
├── progressive-delivery/  # Argo Rollouts canary + AnalysisTemplate
├── policy/
│   ├── kyverno/           # verifyImages, runAsNonRoot, no :latest, resource limits, labels, registries
│   └── network/           # default-deny NetworkPolicies + allowlists, PSA-restricted namespaces
├── secrets/               # External Secrets Operator (Azure Key Vault, workload identity) + SOPS note
├── observability/         # ServiceMonitor + PrometheusRule
├── docs/                  # ARCHITECTURE, PROMOTION, BRANCH-PROTECTION, runbooks
└── .github/               # CI workflows, issue/PR templates, CODEOWNERS, Dependabot
```

---

## Quick start

> Prerequisites: a running AKS cluster, `kubectl` context pointing at it, and
> [Argo CD](https://argo-cd.readthedocs.io/) admin access. Install the local tooling with
> `make setup`.

```bash
# 1. Validate everything locally before touching a cluster
make lint          # yamllint
make build         # kustomize build all overlays
make test          # kubeconform + kyverno test + conftest

# 2. Install Argo CD (reference manifests / Helm values in bootstrap/)
kubectl apply -k bootstrap/argocd

# 3. Apply the AppProjects, then the root app-of-apps Application
kubectl apply -f bootstrap/projects/
kubectl apply -f bootstrap/root-application.yaml

# Argo CD now owns the cluster state declared in this repo.
```

See the [`Makefile`](Makefile) for all targets: `setup lint format test build run security sbom clean`.

---

## Key design decisions

- **App-of-apps + ApplicationSet.** A single root `Application` points at `apps/`, which
  renders one child `Application` per environment via an `ApplicationSet` generator. New
  environments are additive, not copy-paste.
- **Images by digest only.** Every workload references `ghcr.io/aircloud/sample-api@sha256:…`.
  Renovate bumps digests via PR; Kyverno **rejects** any image using a mutable tag or
  `:latest`.
- **Keyless signature verification.** Kyverno `verifyImages` requires a valid cosign
  keyless signature (Fulcio/Rekor) whose certificate identity matches the building
  GitHub Actions workflow. Unsigned images never schedule.
- **Hardened by default.** Every Pod runs `runAsNonRoot`, non-zero UID, read-only root
  filesystem, all capabilities dropped, `seccompProfile: RuntimeDefault`. Namespaces are
  labeled for Pod Security Admission `restricted`.
- **Default-deny networking.** Each namespace ships a default-deny ingress+egress
  `NetworkPolicy` with explicit allowlists.
- **No plaintext secrets, ever.** Secrets are synced from Azure Key Vault by External
  Secrets Operator using AKS workload identity (OIDC, no static credentials). A SOPS+age
  alternative is documented in [`secrets/README.md`](secrets/README.md).

---

## Security

Supply-chain and platform controls are summarized in [`SECURITY.md`](SECURITY.md) and
[`docs/SUPPLY-CHAIN.md`](docs/SUPPLY-CHAIN.md). Report vulnerabilities privately — see
[`SECURITY.md`](SECURITY.md).

## Contributing

Read [`CONTRIBUTING.md`](CONTRIBUTING.md). We use **Conventional Commits**, **signed
(verified) commits**, **release-please** for automated releases, and enforce branch
protection via a **GitHub Ruleset** (see [`docs/BRANCH-PROTECTION.md`](docs/BRANCH-PROTECTION.md)).

## License

Apache-2.0 — see [`LICENSE`](LICENSE).
