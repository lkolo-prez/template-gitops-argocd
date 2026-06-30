# Security Policy

## Reporting a vulnerability

**Do not open a public issue for security vulnerabilities.**

Report privately through GitHub's [private vulnerability reporting](https://docs.github.com/en/code-security/security-advisories/guidance-on-reporting-and-writing/privately-reporting-a-security-vulnerability):

> Repository → **Security** tab → **Report a vulnerability**

Alternatively, email **security@aircloud.com.pl** (PGP key published at the address in our
`security.txt`). Machine-readable contact details:
[`https://aircloud.com.pl/.well-known/security.txt`](https://aircloud.com.pl/.well-known/security.txt).

Please include: affected paths/manifests, impact, reproduction steps, and any suggested
remediation.

## Response SLA

| Stage | Target |
| --- | --- |
| Acknowledgement of report | within **2 business days** |
| Initial severity triage (CVSS) | within **5 business days** |
| Fix or mitigation for Critical/High | within **30 days** |
| Fix for Medium/Low | next scheduled release |
| Public disclosure | coordinated, after a fix is available |

We follow coordinated disclosure and will credit reporters who wish to be acknowledged.

## Supported versions

This is a template repository; the `main` branch is supported. Consumers should track
upstream releases and apply Renovate/Dependabot/release-please updates promptly.

## Security posture of this repository

This repo is itself a security control plane. Highlights (full detail in
[`docs/SUPPLY-CHAIN.md`](docs/SUPPLY-CHAIN.md)):

- **No long-lived cloud secrets.** Cloud auth uses GitHub OIDC federated credentials and
  AKS workload identity. No static service-principal passwords in CI or manifests.
- **Images by digest + signature verification.** Kyverno `verifyImages` requires a cosign
  keyless signature; mutable tags and `:latest` are rejected at admission.
- **Hardened workloads.** `runAsNonRoot`, non-zero UID, read-only root filesystem, all
  capabilities dropped, `seccompProfile: RuntimeDefault`; namespaces enforce Pod Security
  Admission `restricted`.
- **Default-deny networking** with explicit allowlists per namespace.
- **CI supply chain.** SHA-pinned Actions, `step-security/harden-runner` with egress
  blocking, least-privilege `permissions`, gitleaks, Trivy, CodeQL/Semgrep, dependency
  review, OpenSSF Scorecard, SBOM (CycloneDX via Syft), SLSA build provenance, cosign
  keyless signing of any published artifacts.
- **No plaintext secrets** are ever committed; External Secrets Operator syncs them from
  Azure Key Vault at runtime.

If you find a manifest that violates any of the above, that is a security bug — please
report it.
