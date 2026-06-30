# OPA/Rego policies for conftest. These mirror the Kyverno ClusterPolicies so the same
# guarantees are enforced at PR time against the RENDERED manifests (kustomize build output),
# before anything reaches the cluster's admission controller.
#
# Run with: conftest test --policy .config/conftest dist/*.rendered.yaml  (see `make conftest`)
package main

import rego.v1

# ---------------------------------------------------------------------------
# Helpers: extract the pod spec from any workload kind we care about.
# ---------------------------------------------------------------------------

# Kinds that embed a pod template under spec.template.spec.
_workload_kinds := {"Deployment", "StatefulSet", "DaemonSet", "Job", "ReplicaSet", "Rollout"}

# pod_spec returns the PodSpec for both bare Pods and workload controllers.
pod_spec contains spec if {
	input.kind == "Pod"
	spec := input.spec
}

pod_spec contains spec if {
	_workload_kinds[input.kind]
	spec := input.spec.template.spec
}

# all_containers yields every regular + init container of the workload/pod.
all_containers contains c if {
	some spec in pod_spec
	some c in spec.containers
}

all_containers contains c if {
	some spec in pod_spec
	some c in spec.initContainers
}

_name := input.metadata.name

# ---------------------------------------------------------------------------
# restrict-image-registries: images must come from ghcr.io/aircloud/.
# ---------------------------------------------------------------------------
deny contains msg if {
	some c in all_containers
	not startswith(c.image, "ghcr.io/aircloud/")
	msg := sprintf("%s/%s: image %q is not from ghcr.io/aircloud/", [input.kind, _name, c.image])
}

# ---------------------------------------------------------------------------
# disallow-latest-tag: no ":latest" and no untagged/undigested images.
# ---------------------------------------------------------------------------
deny contains msg if {
	some c in all_containers
	endswith(c.image, ":latest")
	msg := sprintf("%s/%s: image %q uses the :latest tag", [input.kind, _name, c.image])
}

deny contains msg if {
	some c in all_containers
	not contains(c.image, "@sha256:")
	not contains(c.image, ":")
	msg := sprintf("%s/%s: image %q has no tag or digest", [input.kind, _name, c.image])
}

# ---------------------------------------------------------------------------
# require runAsNonRoot (pod or container level).
# ---------------------------------------------------------------------------
deny contains msg if {
	some spec in pod_spec
	some c in spec.containers
	not _runs_as_non_root(spec, c)
	msg := sprintf("%s/%s: container %q must set runAsNonRoot: true", [input.kind, _name, c.name])
}

_runs_as_non_root(_, c) if c.securityContext.runAsNonRoot == true

_runs_as_non_root(spec, _) if spec.securityContext.runAsNonRoot == true

# ---------------------------------------------------------------------------
# disallow privilege escalation and privileged containers.
# ---------------------------------------------------------------------------
deny contains msg if {
	some c in all_containers
	not c.securityContext.allowPrivilegeEscalation == false
	msg := sprintf("%s/%s: container %q must set allowPrivilegeEscalation: false", [input.kind, _name, c.name])
}

deny contains msg if {
	some c in all_containers
	c.securityContext.privileged == true
	msg := sprintf("%s/%s: container %q must not be privileged", [input.kind, _name, c.name])
}

# ---------------------------------------------------------------------------
# drop ALL capabilities.
# ---------------------------------------------------------------------------
deny contains msg if {
	some c in all_containers
	not _drops_all_caps(c)
	msg := sprintf("%s/%s: container %q must drop ALL capabilities", [input.kind, _name, c.name])
}

_drops_all_caps(c) if {
	some cap in c.securityContext.capabilities.drop
	cap == "ALL"
}

# ---------------------------------------------------------------------------
# readOnlyRootFilesystem.
# ---------------------------------------------------------------------------
deny contains msg if {
	some c in all_containers
	not c.securityContext.readOnlyRootFilesystem == true
	msg := sprintf("%s/%s: container %q must set readOnlyRootFilesystem: true", [input.kind, _name, c.name])
}

# ---------------------------------------------------------------------------
# require CPU + memory requests and limits.
# ---------------------------------------------------------------------------
deny contains msg if {
	some c in all_containers
	some field in {"requests", "limits"}
	some resource in {"cpu", "memory"}
	not c.resources[field][resource]
	msg := sprintf("%s/%s: container %q is missing resources.%s.%s", [input.kind, _name, c.name, field, resource])
}
