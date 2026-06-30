#!/usr/bin/env bash
# Render every overlay on the base ref and the PR head, then emit a unified diff of the
# resulting Kubernetes objects. Used by the render-diff CI job to comment on PRs.
set -euo pipefail

BASE_REF="${1:-origin/main}"
OVERLAYS=(overlays/dev overlays/staging overlays/prod)
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

render_all() {
  local dest="$1"
  mkdir -p "$dest"
  for o in "${OVERLAYS[@]}"; do
    name="$(echo "$o" | tr '/' '-')"
    kustomize build "$o" 2>/dev/null | sort >"$dest/$name.yaml" || true
  done
}

echo "Rendering PR head..."
render_all "$WORK/head"

echo "Rendering base ($BASE_REF)..."
git worktree add --quiet --detach "$WORK/base-tree" "$BASE_REF" 2>/dev/null || {
  echo "Could not check out $BASE_REF; showing head only."
  exit 0
}
( cd "$WORK/base-tree" && \
  for o in "${OVERLAYS[@]}"; do
    name="$(echo "$o" | tr '/' '-')"
    kustomize build "$o" 2>/dev/null | sort >"$WORK/base-$name.yaml" || true
  done )
git worktree remove --force "$WORK/base-tree" 2>/dev/null || true

CHANGED=0
for o in "${OVERLAYS[@]}"; do
  name="$(echo "$o" | tr '/' '-')"
  if ! diff -u "$WORK/base-$name.yaml" "$WORK/head/$name.yaml" >"$WORK/$name.diff" 2>/dev/null; then
    if [ -s "$WORK/$name.diff" ]; then
      CHANGED=1
      echo "### Rendered diff: \`$o\`"
      echo '```diff'
      cat "$WORK/$name.diff"
      echo '```'
      echo
    fi
  fi
done

if [ "$CHANGED" -eq 0 ]; then
  echo "_No changes to rendered Kubernetes objects in any overlay._"
fi
