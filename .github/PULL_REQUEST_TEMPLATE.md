<!--
Thanks for your contribution! A merge here changes a live AKS cluster via Argo CD.
Title must follow Conventional Commits, e.g. "feat(overlays/prod): raise HPA max replicas".
-->

## What & why

<!-- What does this change and why is it needed? Link issues with "Closes #123". -->

## Affected environments

- [ ] dev
- [ ] staging
- [ ] prod
- [ ] cluster-wide (bootstrap / policy / secrets)

## Render diff

<!-- The render-diff CI job will comment with the exact rendered object changes.
     Summarize the intent of those changes here. -->

## Checklist

- [ ] Commits follow **Conventional Commits** and are **signed/verified**.
- [ ] `make build test lint` pass locally.
- [ ] Container images are pinned **by digest** (`@sha256:…`), never a mutable tag or `:latest`.
- [ ] Any new/changed Pod keeps the hardened `securityContext` and resource **requests + limits**.
- [ ] New namespaces are PSA-`restricted` and ship a **default-deny** NetworkPolicy.
- [ ] No plaintext secrets added; secret material uses `ExternalSecret`.
- [ ] GitHub Actions (if changed) are **SHA-pinned** with a `# vX.Y.Z` comment.
- [ ] Docs/runbooks updated where behavior changed.

## Rollback plan

<!-- How do we revert if Argo CD sync causes problems? (e.g. revert this PR; Argo self-heals.) -->
