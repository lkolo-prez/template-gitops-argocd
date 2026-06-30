# Branch protection (GitHub Rulesets)

`main` is the **GitOps source of truth** — Argo CD continuously syncs the cluster to whatever is
on this branch. A bad or unreviewed commit to `main` becomes a live cluster change, so branch
protection here is a production safety control, not just hygiene.

Configure it under **Settings → Rules → Rulesets → New branch ruleset**, or apply it as code
with the GitHub API / Terraform.

## Target

- **Ruleset name**: `protect-main`
- **Enforcement status**: Active
- **Target branches**: include the default branch (`main`).
- **Bypass list**: empty (no roles or apps bypass — not even admins).

## Required rules

| Rule | Setting |
| --- | --- |
| Restrict deletions | ✅ on |
| Restrict force pushes (non-fast-forward) | ✅ on |
| Require linear history | ✅ on |
| Require signed commits | ✅ on |
| Require a pull request before merging | ✅ on |
| — Required approvals | **2** |
| — Dismiss stale approvals on new commits | ✅ on |
| — Require review from Code Owners | ✅ on (see [`.github/CODEOWNERS`](../.github/CODEOWNERS)) |
| — Require approval of the most recent push | ✅ on |
| — Require conversation resolution before merging | ✅ on |
| Require status checks to pass | ✅ on |
| — Require branches to be up to date before merging | ✅ on |
| Block force pushes | ✅ on |

## Required status checks

Add these checks (the job `name:` values from the workflows) as **required**:

- `yamllint` — from [`validate.yml`](../.github/workflows/validate.yml)
- `kustomize build (all overlays)` — from [`validate.yml`](../.github/workflows/validate.yml)
- `kubeconform schema validation` — from [`validate.yml`](../.github/workflows/validate.yml)
- `kyverno policy tests` — from [`validate.yml`](../.github/workflows/validate.yml)
- `conftest (OPA/Rego)` — from [`validate.yml`](../.github/workflows/validate.yml)
- `Scorecard analysis` — from [`scorecard.yml`](../.github/workflows/scorecard.yml)

> The `rendered manifest diff` job is informational (PR-only) and is **not** a required check.
> Status-check names must match the job `name:` exactly. A new required check only takes effect
> after it has reported at least once.

## Argo CD safety (defense in depth)

Branch protection guards what enters `main`; pair it with Argo CD guardrails so a mistake cannot
silently reach production:

- **Manual sync for `prod`** (`syncPolicy.automated` disabled, or `prod` behind an Argo CD sync
  window) so production promotion is a deliberate action.
- **`selfHeal: true`** so out-of-band cluster edits are reverted to Git.
- **Kyverno policies in `Enforce`** (see [`policy/kyverno`](../policy/kyverno)) reject
  unsigned images / privileged pods at admission — a second gate after review.

## Signed commits

Verified commits are required. Contributors configure signing once (SSH signing is simplest):

```bash
git config --global gpg.format ssh
git config --global user.signingkey ~/.ssh/id_ed25519.pub
git config --global commit.gpgsign true
# Add the key under GitHub → Settings → SSH and GPG keys → "Signing Key".
```

## Apply as code (optional)

```bash
gh api -X POST repos/aircloud/template-gitops-argocd/rulesets \
  --input .github/rulesets/protect-main.json
```

or manage it with the `integrations/github` Terraform provider
(`github_repository_ruleset`). Keep the JSON/HCL in version control and review changes like any
other code.
