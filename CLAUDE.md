# CLAUDE.md

Guidance for **Claude Code** (and any Claude-based assistant) working in this repository.

## What this repo is

`template-gitops-argocd` is the **GitOps source of truth** for an Azure AKS cluster managed
by **Argo CD** (app-of-apps) with **Kustomize** overlays. There is **no application source
code** here — only declarative Kubernetes manifests, policies, and CI. A merge to `main`
changes a live cluster, so correctness and security matter more than speed.

## Golden rules (do not violate)

1. **Images by digest only.** Reference container images as
   `ghcr.io/aircloud/<svc>@sha256:<64-hex>`. Never introduce a mutable tag or `:latest`.
   Kyverno and `make test` reject these.
2. **Keep workloads hardened.** Any Pod spec you touch must retain:
   `runAsNonRoot: true`, non-zero `runAsUser`/`runAsGroup`, `readOnlyRootFilesystem: true`,
   `allowPrivilegeEscalation: false`, `capabilities.drop: [ALL]`,
   `seccompProfile.type: RuntimeDefault`, plus resource requests **and** limits.
3. **No plaintext secrets.** Never write a `Secret` with literal data. Use the
   `ExternalSecret` pattern in `secrets/`.
4. **Namespaces stay `restricted`.** New namespaces need the Pod Security Admission
   `restricted` labels and a default-deny NetworkPolicy.
5. **SHA-pin all GitHub Actions** with a trailing `# vX.Y.Z` comment. Never `@v4`/`@main`.

## Repository map

- `bootstrap/` — Argo CD install reference, `AppProject`s, root app-of-apps `Application`.
- `apps/` — `ApplicationSet`/`Application` manifests pointing back at this repo.
- `base/` + `overlays/{dev,staging,prod}/` — Kustomize for the sample service.
- `progressive-delivery/` — Argo Rollouts canary + `AnalysisTemplate`.
- `policy/kyverno/`, `policy/network/` — admission policies and NetworkPolicies.
- `secrets/` — External Secrets Operator wiring (Azure Key Vault, workload identity).
- `observability/` — `ServiceMonitor` + `PrometheusRule`.
- `docs/` — architecture, promotion flow, branch protection, runbooks.

## Commands you should use (these are the REAL commands)

```bash
make setup     # install/verify tooling
make lint      # yamllint
make format    # prettier --write on YAML/JSON/Markdown
make build     # kustomize build of every overlay
make test      # kubeconform + kyverno test + conftest
make security  # gitleaks + trivy config + kyverno lint
make sbom      # syft -> CycloneDX SBOM of pinned images
make clean
```

Always run `make build test lint` before proposing a change. Prefer editing existing
overlays over copying YAML.

## How to make common changes

- **Bump an image:** change only the `newName`/`digest` in the relevant
  `overlays/<env>/kustomization.yaml` `images:` block. Renovate normally does this.
- **Change replicas/resources per env:** edit the overlay patch, not `base/`.
- **Add a policy:** put it under `policy/kyverno/`, add a `kyverno test` case, run `make test`.
- **Add an environment:** extend the `ApplicationSet` generator in `apps/`; do not fork overlays by hand unless the env genuinely diverges.

## Style

- 2-space YAML, LF line endings, `---` document start (enforced by yamllint/editorconfig).
- Conventional Commits, signed/verified. Open a PR; never push to `main`.
- Keep `AGENTS.md`, `.github/copilot-instructions.md`, and `.cursor/rules/00-project.mdc`
  in sync with this file if you change the rules above.
