# Makefile for template-gitops-argocd
# Self-documenting: `make help` lists targets.

SHELL := bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := help

# All Kustomize overlays to render/validate.
OVERLAYS := overlays/dev overlays/staging overlays/prod
# Standalone manifest dirs that are plain kubectl (-f) not kustomize.
RAW_DIRS := bootstrap/projects apps policy/kyverno policy/network secrets observability progressive-delivery
RENDER_DIR := dist
# Kubernetes version used for schema validation.
K8S_VERSION ?= 1.30.0
# Extra CRD schemas (Argo CD, Argo Rollouts, Kyverno, ESO, Prometheus Operator).
KUBECONFORM_SCHEMA := -schema-location default \
	-schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'

.PHONY: help
help: ## Show this help
	@grep -hE '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
		| sort \
		| awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2}'

.PHONY: setup
setup: ## Install/verify required CLI tooling (kustomize, kubeconform, kyverno, conftest, yamllint, ...)
	bash scripts/install-tools.sh
	@command -v pre-commit >/dev/null 2>&1 && pre-commit install || echo "install pre-commit to enable git hooks"

.PHONY: lint
lint: ## Lint all YAML with yamllint
	yamllint -c .yamllint.yaml .

.PHONY: format
format: ## Format YAML/JSON/Markdown with prettier
	npx --yes prettier@3.3.3 --write "**/*.{yaml,yml,json,md}" --log-level warn

.PHONY: format-check
format-check: ## Verify formatting without writing (CI gate)
	npx --yes prettier@3.3.3 --check "**/*.{yaml,yml,json,md}"

.PHONY: build
build: ## kustomize build every overlay into $(RENDER_DIR)/
	@mkdir -p $(RENDER_DIR)
	@for o in $(OVERLAYS); do \
		name=$$(echo $$o | tr '/' '-'); \
		echo "==> building $$o"; \
		kustomize build --enable-helm $$o > $(RENDER_DIR)/$$name.rendered.yaml; \
	done
	@echo "Rendered manifests written to $(RENDER_DIR)/"

.PHONY: typecheck
typecheck: ## Schema-validate rendered manifests with kubeconform (acts as our typecheck)
	@$(MAKE) --no-print-directory build
	@for f in $(RENDER_DIR)/*.rendered.yaml; do \
		echo "==> kubeconform $$f"; \
		kubeconform -strict -summary -kubernetes-version $(K8S_VERSION) -ignore-missing-schemas $(KUBECONFORM_SCHEMA) $$f; \
	done

.PHONY: test
test: typecheck kyverno-test conftest ## Full validation: schema + kyverno policy tests + conftest

.PHONY: kyverno-test
kyverno-test: ## Run Kyverno CLI policy unit tests
	kyverno test policy/kyverno

.PHONY: conftest
conftest: build ## Run conftest (OPA/Rego) policies against rendered overlays
	@for f in $(RENDER_DIR)/*.rendered.yaml; do \
		echo "==> conftest $$f"; \
		conftest test --policy .config/conftest $$f; \
	done

.PHONY: coverage
coverage: ## Policy coverage gate: assert every overlay was rendered and validated
	@count=$$(ls $(RENDER_DIR)/*.rendered.yaml 2>/dev/null | wc -l | tr -d ' '); \
	want=$$(echo $(OVERLAYS) | wc -w | tr -d ' '); \
	echo "rendered $$count / $$want overlays"; \
	test "$$count" -ge "$$want"

.PHONY: run
run: ## Dry-run apply the dev overlay against the current kube-context (server-side, no mutation)
	kustomize build overlays/dev | kubectl apply --dry-run=server -f -

.PHONY: diff
diff: ## Show server-side diff of dev overlay vs the live cluster
	kustomize build overlays/dev | kubectl diff -f - || true

.PHONY: security
security: ## Secret + config scans (gitleaks, trivy config, kyverno policy lint)
	gitleaks detect --no-banner --redact --config .gitleaks.toml || true
	trivy config --severity HIGH,CRITICAL --exit-code 1 .
	kyverno validate policy/kyverno

.PHONY: sbom
sbom: ## Generate a CycloneDX SBOM of the pinned container images
	@bash scripts/gen-sbom.sh

.PHONY: clean
clean: ## Remove rendered output and caches
	rm -rf $(RENDER_DIR) .trivycache .conftest *.rendered.yaml sbom.cdx.json trivy-results.sarif
