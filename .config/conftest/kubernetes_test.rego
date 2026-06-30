# Unit tests for kubernetes.rego. Run with: conftest verify --policy .config/conftest
package main

import rego.v1

# A fully compliant Deployment must produce zero denials.
test_compliant_deployment_allowed if {
	count(deny) == 0 with input as _good_deployment
}

# A bad Deployment must trip every category of denial.
test_bad_deployment_denied if {
	results := deny with input as _bad_deployment
	count(results) > 0
}

# Foreign registry is denied.
test_foreign_registry_denied if {
	some msg in deny with input as _bad_deployment
	contains(msg, "ghcr.io/aircloud")
}

# :latest is denied.
test_latest_tag_denied if {
	some msg in deny with input as _bad_deployment
	contains(msg, ":latest")
}

_good_deployment := {
	"apiVersion": "apps/v1",
	"kind": "Deployment",
	"metadata": {"name": "sample-api"},
	"spec": {"template": {"spec": {
		"securityContext": {"runAsNonRoot": true},
		"containers": [{
			"name": "app",
			"image": "ghcr.io/aircloud/sample-api@sha256:aaaa1111aaaa1111aaaa1111aaaa1111aaaa1111aaaa1111aaaa1111aaaa1111",
			"securityContext": {
				"runAsNonRoot": true,
				"allowPrivilegeEscalation": false,
				"privileged": false,
				"readOnlyRootFilesystem": true,
				"capabilities": {"drop": ["ALL"]},
			},
			"resources": {
				"requests": {"cpu": "50m", "memory": "64Mi"},
				"limits": {"cpu": "250m", "memory": "256Mi"},
			},
		}],
	}}},
}

_bad_deployment := {
	"apiVersion": "apps/v1",
	"kind": "Deployment",
	"metadata": {"name": "rogue"},
	"spec": {"template": {"spec": {"containers": [{
		"name": "app",
		"image": "docker.io/library/nginx:latest",
		"securityContext": {
			"allowPrivilegeEscalation": true,
			"privileged": true,
			"readOnlyRootFilesystem": false,
		},
	}]}}},
}
