<p align="center">
  <a href="https://aircloud.com.pl"><img src=".github/assets/banner.png" alt="AIRCLOUD: DevOps, cloud and AI engineering" width="100%"></a>
</p>

# template-gitops-argocd

**GitOps source of truth for AKS: Argo CD app-of-apps, Kustomize overlays, Argo Rollouts and Kyverno policy gates.**

[![Validate](https://github.com/lkolo-prez/template-gitops-argocd/actions/workflows/validate.yml/badge.svg)](https://github.com/lkolo-prez/template-gitops-argocd/actions/workflows/validate.yml)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](./LICENSE)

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
template.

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

## What's inside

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

## Usage

Create a new repository from this template (or use **Use this template** on GitHub):

```bash
gh repo create <your-org>/<name> --template lkolo-prez/template-gitops-argocd --private --clone
```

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

Supply-chain and platform controls are summarized in [`SECURITY.md`](SECURITY.md). Report vulnerabilities privately — see
[`SECURITY.md`](SECURITY.md).

## Contributing

Read [`CONTRIBUTING.md`](CONTRIBUTING.md). We use **Conventional Commits**, **signed
(verified) commits**, **release-please** for automated releases, and enforce branch
protection via a **GitHub Ruleset** (see [`docs/BRANCH-PROTECTION.md`](docs/BRANCH-PROTECTION.md)).

## License

Apache-2.0 — see [`LICENSE`](LICENSE).

---

## Part of the AIRCLOUD golden path

| Repository | What it is |
| --- | --- |
| [00-engineering-standards](https://github.com/lkolo-prez/00-engineering-standards) | Golden paths, security baseline, AI-assistant policy (handbook) |
| [template-terraform-azure](https://github.com/lkolo-prez/template-terraform-azure) | Terraform on Azure: private AKS, Key Vault, ACR, OIDC, policy-as-code |
| **template-gitops-argocd** (this repo) | Argo CD, Kustomize, Argo Rollouts, Kyverno, External Secrets |
| [template-backend-python](https://github.com/lkolo-prez/template-backend-python) | FastAPI, Python 3.12, uv, ruff, pytest |
| [template-backend-go](https://github.com/lkolo-prez/template-backend-go) | Go 1.23, chi, slog, OpenTelemetry, golangci-lint |
| [template-backend-typescript](https://github.com/lkolo-prez/template-backend-typescript) | Node 22, TypeScript, Fastify 5, Zod, Vitest, pnpm |
| [template-frontend-nextjs](https://github.com/lkolo-prez/template-frontend-nextjs) | Next.js 15, React 19, Tailwind v4, Playwright, Lighthouse CI |
| [.github](https://github.com/lkolo-prez/.github) | Reusable CI/CD workflows and community-health defaults |

Terraform modules for Azure: [AIRCLOUD-PL](https://github.com/AIRCLOUD-PL).

Built and maintained by [AIRCLOUD](https://aircloud.com.pl): DevOps, cloud and AI engineering. Need help adopting the golden path? See [aircloud.com.pl/consulting](https://aircloud.com.pl/consulting).
