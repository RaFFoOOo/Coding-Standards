#!/usr/bin/env bash
# Adds the files of the version that is live now to the build about to replace it.
#
# A deploy replaces the whole site, and a page opened before it still asks for the files of its own
# version, the first time it opens another page. Those files carry a code of their content in the
# name, so both versions stand side by side. Only the version that is live is read, never the files
# it had kept from the one before: the site does not grow at each deploy.
#
# The site itself says which files it has: its page names the first ones, and each file names the
# next. They are taken as served, with the environment's values already in them.
#
# Usage: keep-live-files.sh <live-site-url> <new-build-dir>
#
# A site that cannot be read, or not whole, never stops a deploy: it warns, and exits 0.

set -euo pipefail

SITE="${1:?usage: keep-live-files.sh <live-site-url> <new-build-dir>}"
SITE="${SITE%/}"
BUILD="${2:?usage: keep-live-files.sh <live-site-url> <new-build-dir>}"
CODED_NAME='(chunk|main|styles)-[A-Za-z0-9_-]{8}\.(js|css)'

LIVE="$(mktemp -d)"
trap 'rm -rf "$LIVE"' EXIT
mkdir "$LIVE/files"

warn() { echo "::warning title=Previous version's files::$1"; }

# The coded names written in the given files, one per line, each once.
names_in() { { grep -ohE "$CODED_NAME" "$@" || true; } | sort -u; }

# Fetches every name listed in $1 into the files folder; a missing one is left out, never replaced by an error page.
fetch_all() {
  sed -E "s|(.*)|url = \"$SITE/\1\"\noutput = \"$LIVE/files/\1\"|" "$1" \
    | curl --silent --fail --location --compressed --retry 2 --max-time 60 --parallel --parallel-max 8 --config - || true
}

# --location: a site's first address may send on to the domain visitors use.
if ! curl --silent --fail --location --compressed --retry 2 --max-time 20 --output "$LIVE/index.html" "$SITE/"; then
  warn "$SITE could not be read: pages open now reload once after this deploy."
  exit 0
fi

: > "$LIVE/known"
names_in "$LIVE/index.html" > "$LIVE/next"
while [[ -s "$LIVE/next" ]]; do
  fetch_all "$LIVE/next"
  sort -u "$LIVE/known" "$LIVE/next" -o "$LIVE/known"
  arrived=()
  while read -r name; do [[ -f "$LIVE/files/$name" ]] && arrived+=("$LIVE/files/$name"); done < "$LIVE/next"
  [[ "${#arrived[@]}" -gt 0 ]] || break
  names_in "${arrived[@]}" | comm -23 - "$LIVE/known" > "$LIVE/following"
  mv "$LIVE/following" "$LIVE/next"
done

kept=0 missing=0
while read -r name; do
  if [[ ! -f "$LIVE/files/$name" ]]; then
    missing=$((missing + 1))
  elif [[ ! -e "$BUILD/$name" ]]; then   # the same name in both: the new build's own file stays
    cp "$LIVE/files/$name" "$BUILD/$name"
    kept=$((kept + 1))
  fi
done < "$LIVE/known"

if [[ ! -s "$LIVE/known" || "$missing" -gt 0 ]]; then
  warn "$SITE names $(wc -l < "$LIVE/known" | tr -d ' ') files and $missing could not be read: an open page that needs one reloads once."
fi
echo "Live version: $(wc -l < "$LIVE/known" | tr -d ' ') files; $kept kept beside the new build."
