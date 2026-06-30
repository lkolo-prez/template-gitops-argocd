#!/usr/bin/env bash
# Pre-commit guard: fail if any container image is referenced by a mutable tag instead of a
# digest. Allows the Kustomize `images:` form (newName + digest on separate lines) and the
# inline `image: repo@sha256:...` form.
set -euo pipefail

status=0

for file in "$@"; do
  # Skip non-manifest files quickly.
  case "$file" in
    *.yaml | *.yml) ;;
    *) continue ;;
  esac

  # Lines like `image: something:tag` that are NOT digests.
  while IFS= read -r line; do
    # Match `image:` values.
    ref="$(printf '%s' "$line" | sed -nE 's/^[[:space:]]*-?[[:space:]]*image:[[:space:]]*"?([^"#]+)"?.*$/\1/p')"
    [ -z "$ref" ] && continue
    # Allowed: contains @sha256: digest.
    if printf '%s' "$ref" | grep -q '@sha256:[a-f0-9]\{64\}'; then
      continue
    fi
    # Allow placeholders/templated values (e.g. {{ ... }}).
    if printf '%s' "$ref" | grep -q '{{'; then
      continue
    fi
    echo "::error file=$file::Image '$ref' is not pinned by digest (@sha256:...). Mutable tags are forbidden."
    status=1
  done <"$file"

  # Explicitly forbid `:latest` and bare `tag:` in kustomize images blocks.
  if grep -nE 'newTag:[[:space:]]*("?latest"?)' "$file" >/dev/null 2>&1; then
    grep -nE 'newTag:[[:space:]]*("?latest"?)' "$file" | while IFS= read -r m; do
      echo "::error file=$file::Found ':latest' / mutable newTag: $m"
    done
    status=1
  fi
done

exit "$status"
