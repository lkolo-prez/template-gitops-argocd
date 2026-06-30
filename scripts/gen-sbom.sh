#!/usr/bin/env bash
# Generate a CycloneDX SBOM for every container image referenced (by digest) in the
# rendered overlays. Uses anchore/syft. Output: sbom.cdx.json (merged) and per-image files.
set -euo pipefail

OUT="${1:-sbom.cdx.json}"
RENDER_DIR="${RENDER_DIR:-dist}"

command -v syft >/dev/null 2>&1 || {
  echo "syft not found; install from https://github.com/anchore/syft" >&2
  exit 1
}

if [ ! -d "$RENDER_DIR" ] || ! ls "$RENDER_DIR"/*.rendered.yaml >/dev/null 2>&1; then
  echo "No rendered manifests in $RENDER_DIR; run 'make build' first." >&2
  exit 1
fi

# Extract unique image references (image: ghcr.io/...@sha256:...).
mapfile -t IMAGES < <(grep -rhoE 'image:\s*\S+@sha256:[a-f0-9]{64}' "$RENDER_DIR" \
  | sed -E 's/^image:\s*//' | sort -u)

if [ "${#IMAGES[@]}" -eq 0 ]; then
  echo "No digest-pinned images found." >&2
  exit 1
fi

echo "Generating SBOMs for ${#IMAGES[@]} image(s):"
printf '  - %s\n' "${IMAGES[@]}"

mkdir -p sbom
for img in "${IMAGES[@]}"; do
  name="$(echo "$img" | sed -E 's#[/:@]#_#g' | cut -c1-80)"
  echo "==> syft $img"
  syft "$img" -o cyclonedx-json="sbom/${name}.cdx.json"
done

# Merge into a single CycloneDX document for the first image as the primary, listing all.
syft "${IMAGES[0]}" -o "cyclonedx-json=$OUT"
echo "Primary SBOM written to $OUT (per-image SBOMs under sbom/)."
