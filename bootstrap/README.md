# bootstrap/

Everything needed to **bring up Argo CD** and have it take ownership of this repository.

## Order of operations

```bash
# 1. Install Argo CD (pinned upstream manifests + hardening patch via Kustomize).
kubectl apply -k bootstrap/argocd

# 2. Wait for Argo CD to be healthy.
kubectl -n argocd rollout status deploy/argocd-server --timeout=300s

# 3. Create the AppProjects (RBAC + allowed sources/destinations).
kubectl apply -f bootstrap/projects/

# 4. Apply the root Application (app-of-apps). Argo CD now manages everything else.
kubectl apply -f bootstrap/root-application.yaml
```

After step 4, Argo CD reconciles `apps/` (an `ApplicationSet`) which generates one child
`Application` per environment. Do not `kubectl apply` application manifests by hand again —
let Argo CD do it from `main`.

## Files

| File | Purpose |
| --- | --- |
| `argocd/kustomization.yaml` | Pins the upstream Argo CD install by **commit SHA** and layers a hardening patch. |
| `argocd/namespace.yaml` | `argocd` namespace, PSA-restricted-friendly labels. |
| `argocd/argocd-cm-patch.yaml` | Argo CD config: resource exclusions, signature verification keys, Kustomize build options. |
| `argocd/argocd-rbac-cm-patch.yaml` | Least-privilege RBAC (read-only default, scoped admin). |
| `projects/platform-appproject.yaml` | `AppProject` allowing only this repo as source and our cluster namespaces as destinations. |
| `projects/infra-appproject.yaml` | `AppProject` for cluster-scoped infra (policies, namespaces). |
| `root-application.yaml` | The **app-of-apps** root `Application` pointing at `apps/`. |

## Notes

- Argo CD itself is pinned by Git commit SHA (`targetRevision`) for reproducibility;
  Renovate proposes bumps.
- **GnuPG / cosign signature verification** is enabled in `argocd-cm` so Argo CD only syncs
  signed commits (defense-in-depth on top of the GitHub Ruleset).
- The `argocd` namespace is intended to be managed by your platform/infra pipeline; this
  template provides a reference, not a hardened production install of Argo CD itself.
