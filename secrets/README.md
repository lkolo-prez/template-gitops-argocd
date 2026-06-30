# Secrets

This directory wires **secret material into the cluster without ever committing plaintext**.
Two patterns are supported; this template uses the first.

## 1. External Secrets Operator + Azure Key Vault (default)

The source of truth is **Azure Key Vault**. The [External Secrets Operator (ESO)][eso]
pulls values at runtime and projects them into native Kubernetes `Secret`s.

- [`clustersecretstore-azure-keyvault.yaml`](./clustersecretstore-azure-keyvault.yaml) —
  a `ClusterSecretStore` authenticated with **AKS workload identity** (`authType:
  WorkloadIdentity`). No client secret lives in the cluster; the ESO controller's
  ServiceAccount is federated to a managed identity that has `get`/`list` on the vault.
- [`externalsecret-sample-api.yaml`](./externalsecret-sample-api.yaml) — an `ExternalSecret`
  that references Key Vault secret **names** (e.g. `sample-api-database-url`) and materialises
  them into the `sample-api-secrets` Secret. Only references are in Git, never values.

### Prerequisites (provisioned out-of-band by IaC, not here)

1. A Key Vault, with the managed identity granted secret `get`/`list`.
2. A user-assigned managed identity + **federated credential** trusting the ESO
   ServiceAccount (`external-secrets/external-secrets`).
3. ESO installed in the cluster (delivered as a separate infra Application).

### Consuming a secret

Once the keys exist in the vault, reference the generated Secret from the workload, e.g. add
to the Deployment in an overlay:

```yaml
envFrom:
  - secretRef:
      name: sample-api-secrets
```

## 2. SOPS + age (alternative)

If you prefer secrets to live **encrypted in Git** rather than in an external vault, use
[SOPS][sops] with [age][age] keys, decrypted at apply time by the
[KSOPS][ksops] Argo CD plugin (or `helm-secrets`):

- Encrypt: `sops --encrypt --age <recipient-public-key> secret.yaml > secret.enc.yaml`.
- Commit only the `*.enc.yaml`; the age **private** key is held by Argo CD / CI, never in Git.
- `.gitleaks.toml` and pre-commit hooks still scan for accidental plaintext leaks.

The ESO pattern is preferred for AKS because it keeps secrets out of Git entirely and
leverages workload identity for keyless auth.

[eso]: https://external-secrets.io/
[sops]: https://github.com/getsops/sops
[age]: https://github.com/FiloSottile/age
[ksops]: https://github.com/viaduct-ai/kustomize-sops
