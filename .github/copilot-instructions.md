# GitHub Copilot — repository custom instructions

These instructions apply to GitHub Copilot (chat and code completion) in this repository.
They mirror [`CLAUDE.md`](../CLAUDE.md) and [`AGENTS.md`](../AGENTS.md).

## Context

This is `template-gitops-argocd`, a **GitOps source-of-truth** repo for an Azure AKS
cluster reconciled by **Argo CD** (app-of-apps) with **Kustomize** overlays. It holds only
declarative Kubernetes YAML, Kyverno policies, NetworkPolicies, External Secrets wiring,
and CI. There is no application source code.

## When suggesting changes, always

- Reference container images **by digest** (`ghcr.io/aircloud/<svc>@sha256:<hex>`), never by
  a mutable tag and never `:latest`.
- Preserve the hardened Pod `securityContext`: `runAsNonRoot: true`, non-zero
  `runAsUser`/`runAsGroup`, `readOnlyRootFilesystem: true`,
  `allowPrivilegeEscalation: false`, `capabilities: { drop: [ALL] }`,
  `seccompProfile: { type: RuntimeDefault }`, and both resource requests and limits.
- Use `ExternalSecret` for secret material — never inline plaintext `Secret` data.
- Keep new namespaces Pod Security Admission `restricted` with a default-deny NetworkPolicy.
- Pin every GitHub Action to a 40-character commit SHA with a trailing `# vX.Y.Z` comment.
- Use 2-space YAML indentation, LF line endings, and a leading `---`.

## Never suggest

- `kubectl apply` against a managed cluster (changes flow through PRs only).
- Floating Action tags (`@v4`, `@main`).
- Hardcoded credentials, tokens, or kubeconfigs (cloud auth is OIDC / workload identity).
- Editing `base/` for environment-specific values — use the overlay patch instead.

## Validation

Suggest running `make build test lint` before committing. Commits use Conventional Commits
and must be signed.
