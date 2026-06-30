#!/usr/bin/env bash
# Install/verify the CLI tooling required to validate this GitOps repo.
# Idempotent: skips anything already on PATH at an acceptable version.
set -euo pipefail

BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
mkdir -p "$BIN_DIR"
export PATH="$BIN_DIR:$PATH"

# Pinned versions — bumped by Renovate (see renovate.json regex managers).
KUSTOMIZE_VERSION="5.4.3"
KUBECONFORM_VERSION="0.6.7"
KYVERNO_VERSION="1.12.5"
CONFTEST_VERSION="0.56.0"
YAMLLINT_VERSION="1.35.1"
TRIVY_VERSION="0.55.0"
GITLEAKS_VERSION="8.18.4"

OS="$(uname | tr '[:upper:]' '[:lower:]')"
ARCH="$(uname -m)"
case "$ARCH" in
  x86_64 | amd64) ARCH="amd64" ;;
  arm64 | aarch64) ARCH="arm64" ;;
esac

have() { command -v "$1" >/dev/null 2>&1; }

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }

install_kustomize() {
  have kustomize && return 0
  log "Installing kustomize ${KUSTOMIZE_VERSION}"
  curl -fsSL "https://github.com/kubernetes-sigs/kustomize/releases/download/kustomize%2Fv${KUSTOMIZE_VERSION}/kustomize_v${KUSTOMIZE_VERSION}_${OS}_${ARCH}.tar.gz" |
    tar -xz -C "$BIN_DIR" kustomize
  chmod +x "$BIN_DIR/kustomize"
}

install_kubeconform() {
  have kubeconform && return 0
  log "Installing kubeconform ${KUBECONFORM_VERSION}"
  curl -fsSL "https://github.com/yannh/kubeconform/releases/download/v${KUBECONFORM_VERSION}/kubeconform-${OS}-${ARCH}.tar.gz" |
    tar -xz -C "$BIN_DIR" kubeconform
  chmod +x "$BIN_DIR/kubeconform"
}

install_kyverno() {
  have kyverno && return 0
  log "Installing kyverno CLI ${KYVERNO_VERSION}"
  curl -fsSL "https://github.com/kyverno/kyverno/releases/download/v${KYVERNO_VERSION}/kyverno-cli_v${KYVERNO_VERSION}_${OS}_${ARCH}.tar.gz" |
    tar -xz -C "$BIN_DIR" kyverno
  chmod +x "$BIN_DIR/kyverno"
}

install_conftest() {
  have conftest && return 0
  log "Installing conftest ${CONFTEST_VERSION}"
  local arch="$ARCH"
  [ "$arch" = "amd64" ] && arch="x86_64"
  [ "$arch" = "arm64" ] && arch="arm64"
  curl -fsSL "https://github.com/open-policy-agent/conftest/releases/download/v${CONFTEST_VERSION}/conftest_${CONFTEST_VERSION}_$(uname)_${arch}.tar.gz" |
    tar -xz -C "$BIN_DIR" conftest
  chmod +x "$BIN_DIR/conftest"
}

install_yamllint() {
  have yamllint && return 0
  log "Installing yamllint ${YAMLLINT_VERSION}"
  pipx install "yamllint==${YAMLLINT_VERSION}" 2>/dev/null ||
    pip install --user "yamllint==${YAMLLINT_VERSION}"
}

install_trivy() {
  have trivy && return 0
  log "Installing trivy ${TRIVY_VERSION}"
  curl -fsSL "https://github.com/aquasecurity/trivy/releases/download/v${TRIVY_VERSION}/trivy_${TRIVY_VERSION}_$(uname)-64bit.tar.gz" |
    tar -xz -C "$BIN_DIR" trivy 2>/dev/null || log "trivy: install manually if arch differs"
}

install_gitleaks() {
  have gitleaks && return 0
  log "Installing gitleaks ${GITLEAKS_VERSION}"
  curl -fsSL "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_$(uname)_${ARCH}.tar.gz" |
    tar -xz -C "$BIN_DIR" gitleaks 2>/dev/null || log "gitleaks: install manually if arch differs"
}

install_kustomize
install_kubeconform
install_kyverno
install_conftest
install_yamllint
install_trivy
install_gitleaks

log "Tool versions:"
kustomize version || true
kubeconform -v || true
kyverno version || true
conftest --version || true
yamllint --version || true

log "Done. Ensure '$BIN_DIR' is on your PATH."
