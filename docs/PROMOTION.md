# Promotion: dev -> staging -> prod

Promotion in this repo is **moving an immutable image digest forward through the overlays**,
one pull request at a time. There is no "deploy" button - merging to `main` is the deploy, and
Argo CD reconciles the change onto the cluster.

## Principles

- **Digests, never tags.** Every overlay pins `ghcr.io/aircloud/sample-api@sha256:<digest>` in
  its `kustomization.yaml` `images:` block. The *same* digest that passed in dev is what gets
  promoted - the artifact is never rebuilt between environments.
- **One environment per PR.** A promotion changes exactly one overlay's digest, so each
  environment has an independent, auditable history and an independent rollback.
- **Forward-only, by copy.** Promoting = copying the digest from the lower overlay into the
  higher one. Rollback = a revert PR that restores the previous digest.

## The flow

```mermaid
sequenceDiagram
    participant CI as CI (app repo)
    participant GHCR as ghcr.io/aircloud
    participant Dev as overlays/dev
    participant Stg as overlays/staging
    participant Prod as overlays/prod
    participant Argo as Argo CD

    CI->>GHCR: build + cosign sign image @sha256:DIGEST
    CI->>Dev: PR bumps dev digest (often automated by Renovate)
    Dev->>Argo: merge -> auto-sync to sample-api-dev
    Note over Dev,Argo: soak / smoke tests in dev
    Dev->>Stg: PR copies dev digest into staging
    Stg->>Argo: merge -> auto-sync to sample-api-staging
    Note over Stg,Argo: integration / load tests in staging
    Stg->>Prod: PR copies staging digest into prod
    Prod->>Argo: merge -> sync to sample-api-prod
```

## Step by step

### 1. Land a new build in dev

The application's own CI builds the image, **signs it with cosign** (keyless), and opens a PR
here that updates `overlays/dev/kustomization.yaml`:

```yaml
images:
  - name: ghcr.io/aircloud/sample-api
    newName: ghcr.io/aircloud/sample-api
    digest: sha256:<new-digest>
```

Renovate typically raises this PR automatically. CI (`validate.yml`) renders and validates the
overlay; on merge, Argo CD auto-syncs `sample-api-dev`.

### 2. Promote dev -> staging

Copy the **exact digest** now running in dev into `overlays/staging/kustomization.yaml`. Open a
PR titled e.g. `promote(staging): sample-api <short-digest>`. Merge after dev has soaked.

### 3. Promote staging -> prod

Copy the staging digest into `overlays/prod/kustomization.yaml`. Prod has extra guardrails:

- **Signed commits required** - the `platform`/`infra` `AppProject`s set `signatureKeys`; Argo
  CD refuses to sync unsigned commits.
- **Weekend freeze** - a `syncWindow` denies automatic prod syncs Sat/Sun (manual sync still
  allowed for emergencies). See `bootstrap/projects/platform-appproject.yaml`.
- **CODEOWNERS review** - prod overlay changes require platform/security approval.

### 4. Verify

```bash
# What will change on the cluster before you merge:
make build                       # renders every overlay into dist/
kustomize build overlays/prod | kubectl diff -f -   # server-side diff vs live (read-only)
```

The PR also gets an automated **rendered-manifest diff** comment from `validate.yml`.

## Rollback

Revert the promotion PR (restores the previous digest) and merge. Argo CD reconciles back to
the prior version. Because every state is a committed digest, rollback is deterministic and
fully audited.

## Canary (optional, progressive-delivery)

For services using `progressive-delivery/` (Argo Rollouts), the prod promotion triggers a
**canary**: traffic shifts 20% -> 40% -> 60% -> 80% with a Prometheus success-rate analysis
gate between steps. A failing analysis aborts and rolls back automatically; the final step is a
manual promotion (`kubectl argo rollouts promote sample-api`). See `docs/ARCHITECTURE.md`.
