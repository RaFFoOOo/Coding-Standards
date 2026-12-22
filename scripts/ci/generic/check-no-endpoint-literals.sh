#!/usr/bin/env bash
# scripts/ci/generic/check-no-endpoint-literals.sh — fail on an address written into the app's code
# or its committed configuration.
#
# Every address the app talks to (the API, the sign-in authority, a storage account) belongs to a
# deployment, so it comes from that deployment's environment variables at deploy time. One written
# into a source file binds every deployment to it: moving the resource then takes a commit and a
# rebuild instead of a changed variable.
#
# Usage: check-no-endpoint-literals.sh [--allow-hosts <file>] <path>...   (directories are scanned recursively)
# Scanned: .ts and .json files, except specs and *.testing.ts. Third-party content the browser loads
# from fixed hosts (fonts in index.html, mock data) is outside the paths a project passes. A W3C XML
# namespace (`http://www.w3.org/2000/svg`) names a vocabulary, not a server, so it is not a hit.
#
# --allow-hosts names the project's public links: hosts a person is sent to (a chat, a map, a review page) that are
# the same in every deployment, one per line, `#` comments. An address passes only over https and when its host is
# exactly one of them, port and sign-in part included, so a look-alike host or an API on any other host still fails.
#
# Exit code: 0 = no literal; 1 = at least one, no path given, or no readable list.

set -euo pipefail

allowed=""
if [[ "${1:-}" == "--allow-hosts" ]]; then
  list="${2:-}"
  [[ -f "$list" ]] || { echo "::error::check-no-endpoint-literals: no list of hosts at '$list'" >&2; exit 1; }
  allowed=$(sed -E 's/#.*//; s/[[:space:]]+//g; /^$/d' "$list")
  shift 2
fi

if [[ $# -eq 0 ]]; then
  echo "::error::check-no-endpoint-literals: no path given" >&2
  exit 1
fi

PATTERN='[a-z][a-z0-9+.-]*://[A-Za-z0-9]'
# One address up to the end of its host: what follows the scheme until a slash, a query, a quote or a space.
ADDRESS="[a-z][a-z0-9+.-]*://[^/?#'\"\`[:space:]]+"

# True when every address on the line is a W3C namespace or goes to an allowed host.
only_public_links() {
  local address
  while IFS= read -r address; do
    [[ "$address" == http://www.w3.org || "$address" == https://www.w3.org ]] && continue
    [[ -n "$allowed" && "$address" == https://* ]] && grep -qxF -- "${address#https://}" <<<"$allowed" && continue
    return 1
  done < <(grep -oE "$ADDRESS" <<<"$1")
}

hits=""
while IFS= read -r hit; do
  [[ -n "$hit" ]] || continue
  only_public_links "$hit" || hits+="$hit"$'\n'
done < <(grep -rnE "$PATTERN" "$@" --include='*.ts' --include='*.json' \
  --exclude='*.spec.ts' --exclude='*.testing.ts' || true)

if [[ -n "$hits" ]]; then
  while IFS= read -r hit; do
    [[ -n "$hit" ]] || continue
    file=${hit%%:*}; rest=${hit#*:}; line=${rest%%:*}
    echo "::error file=$file,line=$line::An address is written into the code; take it from the deployment's configuration (config.json) instead" >&2
  done <<<"$hits"
  printf '%s' "$hits" >&2
  exit 1
fi
echo "check-no-endpoint-literals: no address literal in $*"
