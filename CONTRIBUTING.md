# Contributing

Thanks for contributing to `template-gitops-argocd`. This repository is the **GitOps
source of truth** for an AKS cluster, so a merge here changes a live cluster. Please read
this guide fully before opening a pull request.

## Ground rules

- **Every change is declarative and goes through a PR.** Never `kubectl apply` directly to
  a managed cluster; let Argo CD reconcile from `main`.
- **Conventional Commits are required.** Commit messages are linted in CI and drive
  automated releases via [release-please](https://github.com/googleapis/release-please).
- **Commits must be signed and verified.** See [Signed commits](#signed-commits).
- **Images by digest only.** Reference images as `ghcr.io/aircloud/<svc>@sha256:…`.
  A mutable tag (including `:latest`) will be rejected by `make test` and by Kyverno.

## Local setup

```bash
make setup     # installs/checks kustomize, kubeconform, kyverno, conftest, yamllint, pre-commit
pre-commit install
```

## The development loop

```bash
make lint      # yamllint over all manifests
make build     # kustomize build of every overlay (must succeed)
make test      # kubeconform schema validation + kyverno test + conftest policy tests
make security  # gitleaks + trivy config scan + kyverno policy lint
```

Open a PR. CI runs `validate.yml` (kustomize build, kubeconform, kyverno CLI, conftest,
yamllint) and posts a **render-diff** comment showing exactly which rendered Kubernetes
objects your change adds, removes, or modifies per overlay. Reviewers gate on that diff.

## Conventional Commits

Format: `<type>(<optional scope>): <description>`

Common types: `feat`, `fix`, `docs`, `chore`, `refactor`, `test`, `ci`, `build`, `perf`.

Examples:

```
feat(overlays/prod): raise sample-api HPA max replicas to 12
fix(policy): allow ghcr.io/aircloud/* digests in verifyImages rule
chore(deps): bump sample-api image digest to sha256:abcd…
```

Breaking changes: add a `!` (`feat!: …`) or a `BREAKING CHANGE:` footer.

## Signed commits

All commits on `main` must be **verified**. Configure once:

```bash
# Recommended: SSH signing
git config --global gpg.format ssh
git config --global user.signingkey ~/.ssh/id_ed25519.pub
git config --global commit.gpgsign true
# Add the same public key under GitHub → Settings → SSH and GPG keys → "Signing Key"
```

The GitHub Ruleset (see [`docs/BRANCH-PROTECTION.md`](docs/BRANCH-PROTECTION.md)) rejects
unsigned commits on `main`.

## Pull request checklist

- [ ] Commits follow Conventional Commits and are signed/verified.
- [ ] `make build test lint` pass locally.
- [ ] Images are pinned by digest, not tag.
- [ ] New workloads keep the hardened `securityContext` and resource limits.
- [ ] New namespaces are PSA-`restricted` and ship default-deny NetworkPolicies.
- [ ] Docs updated where behavior changed.

## Code of conduct

This project follows the [Contributor Covenant](CODE_OF_CONDUCT.md).
