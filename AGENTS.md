# AGENTS.md

This file follows the [agents.md](https://agents.md) open standard and is consumed by
Codex, Cursor agents, and other compatible coding agents. It mirrors the rules in
[`CLAUDE.md`](CLAUDE.md) — keep both in sync.

## Project overview

`template-gitops-argocd` is a **GitOps source-of-truth repository** for an Azure AKS
cluster reconciled by **Argo CD** (app-of-apps) using **Kustomize** overlays. It contains
**no application code** — only Kubernetes manifests, Kyverno policies, NetworkPolicies,
External Secrets wiring, observability rules, and CI. A merge to `main` mutates a live
cluster.

## Setup commands

```bash
make setup        # install/verify kustomize, kubeconform, kyverno, conftest, yamllint, pre-commit
pre-commit install
```

## Build / validation commands

```bash
make build        # kustomize build of every overlay (must succeed)
make lint         # yamllint
make format       # prettier --write
make test         # kubeconform schema validation + kyverno test + conftest
make security     # gitleaks + trivy config scan + kyverno policy lint
make sbom         # CycloneDX SBOM via syft
```

Run `make build test lint` before every commit. CI (`/.github/workflows/validate.yml`)
runs the same checks plus a render-diff on PRs.

## Hard constraints (CI and admission will reject violations)

- Container images **must** be referenced by digest: `ghcr.io/aircloud/<svc>@sha256:<hex>`.
  No mutable tags, no `:latest`.
- Pod specs **must** keep the hardened `securityContext` (runAsNonRoot, non-zero UID,
  readOnlyRootFilesystem, no privilege escalation, drop ALL caps, seccomp RuntimeDefault)
  and resource requests + limits.
- Never commit plaintext `Secret` data — use `ExternalSecret` (`secrets/`).
- New namespaces are Pod Security Admission `restricted` and ship a default-deny
  NetworkPolicy.
- All GitHub Actions are pinned to a 40-hex SHA with a `# vX.Y.Z` comment.

## Code style

- YAML: 2-space indent, LF, leading `---`. Enforced by `.editorconfig` and `.yamllint.yaml`.
- Commits: Conventional Commits, signed/verified. Work on a branch, open a PR.

## Where things live

| Area | Path |
| --- | --- |
| Argo CD bootstrap / AppProjects / root app | `bootstrap/` |
| Application / ApplicationSet manifests | `apps/` |
| Kustomize base + overlays | `base/`, `overlays/{dev,staging,prod}/` |
| Progressive delivery (Argo Rollouts) | `progressive-delivery/` |
| Policies | `policy/kyverno/`, `policy/network/` |
| Secrets (External Secrets Operator) | `secrets/` |
| Observability | `observability/` |
| Docs / runbooks | `docs/` |

## Testing instructions

After any change to manifests or policies, run `make test`. To validate a single overlay:
`kustomize build overlays/prod | kubeconform -strict -summary`. To run a Kyverno policy
test: `kyverno test policy/kyverno`.

## PR instructions

- Title and commits follow Conventional Commits.
- Keep `CLAUDE.md`, `.github/copilot-instructions.md`, and `.cursor/rules/00-project.mdc`
  consistent with this file when changing rules.
