#!/usr/bin/env bash
# scripts/ci/generic/check-root-overrides.sh — the app sets the design system's values in its theme file only.
#
# The token package defines the scales and the layout on `:root`; the app's theme file sets the colours it must provide
# and the values the design system documents as a theme's. Any other stylesheet that writes on `:root` redefines the
# design system from the app: two sources for one value, a library whose own comments describe a page the app no longer
# draws, and another app that wants the same look has to copy the file. A value the app needs changed goes into a
# design-system release.
#
# Usage: check-root-overrides.sh <src-dir> <theme-file>   (the theme file relative to <src-dir>)
# Fails when a stylesheet under <src-dir> other than the theme file has a `:root` selector outside a comment.
#
# Exit code: 0 = none; 1 = at least one, or the theme file is missing.

set -euo pipefail

SRC="${1:?usage: check-root-overrides.sh <src-dir> <theme-file>}"
THEME="${2:?usage: check-root-overrides.sh <src-dir> <theme-file>}"
[[ -f "$SRC/$THEME" ]] || { echo "::error::check-root-overrides: $SRC/$THEME is missing" >&2; exit 1; }

hits=$(grep -rnE ':root' "$SRC" --include='*.scss' --include='*.css' \
  | grep -v "^$SRC/$THEME:" \
  | grep -vE '^[^:]+:[0-9]+:[[:space:]]*(//|/\*|\*)' || true)

if [[ -n "$hits" ]]; then
  echo "::error::check-root-overrides: a stylesheet writes on :root outside the theme file. Set a documented value in $THEME, or change the design system in a release:"
  echo "$hits"
  exit 1
fi
echo "check-root-overrides: only $THEME writes on :root"
