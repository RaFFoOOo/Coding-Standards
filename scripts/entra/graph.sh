#!/usr/bin/env bash
# graph.sh — what every scripts/entra script sources: the project's names, the options, the tenant check and the Graph calls.
#
# The project keeps its names in infra/entra/env.sh (example: scripts/entra/env.example.sh). A script asks for a token of the
# account ENTRA_ACCOUNT names and compares its tenant with ENTRA_TENANT, so the CLI's default account never matters: several
# tenants can be signed in on one computer, and a call to the wrong one would change somebody else's directory.

set -euo pipefail

RED=$'\033[0;31m'; GRN=$'\033[0;32m'; YLW=$'\033[0;33m'; CYN=$'\033[0;36m'; CLR=$'\033[0m'
log()  { printf "%s[entra]%s %s\n" "$CYN" "$CLR" "$*" >&2; }
ok()   { printf "%s[entra]%s %s\n" "$GRN" "$CLR" "$*" >&2; }
warn() { printf "%s[entra]%s %s\n" "$YLW" "$CLR" "$*" >&2; }
fail() { printf "%s[entra]%s %s\n" "$RED" "$CLR" "$*" >&2; exit 1; }

# shellcheck disable=SC2034 # read by the scripts that source this file
GRAPH_APP_ID="00000003-0000-0000-c000-000000000000"   # Microsoft Graph's well-known application id
DRY_RUN=false
CHANGES=0
ENTRA_FOLDER="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# load_project — reads the project's names.
load_project() {
    local file="${ENTRA_ENV:-$(git rev-parse --show-toplevel)/infra/entra/env.sh}"
    [[ -f "$file" ]] || fail "no $file: copy scripts/entra/env.example.sh there"
    # shellcheck source=/dev/null
    source "$file"
    : "${GRAPH:=https://graph.microsoft.com/v1.0}"
    [[ -n "${ENTRA_TENANT:-}" && -n "${ENTRA_ACCOUNT:-}" ]] || fail "$file must set ENTRA_TENANT and ENTRA_ACCOUNT"
}

# sign_in — takes a Graph token for ENTRA_ACCOUNT and stops unless it belongs to ENTRA_TENANT.
sign_in() {
    local answer tenant
    answer=$(az account get-access-token --subscription "$ENTRA_ACCOUNT" --resource-type ms-graph -o json 2>/dev/null) \
        || fail "not signed in to $ENTRA_ACCOUNT: az login --tenant $ENTRA_TENANT"
    tenant=$(jq -r .tenant <<< "$answer")
    [[ "$tenant" == "$ENTRA_TENANT" ]] || fail "$ENTRA_ACCOUNT is in tenant $tenant, not $ENTRA_TENANT"
    GRAPH_TOKEN=$(jq -r .accessToken <<< "$answer")
    ok "tenant $tenant"
}

# graph METHOD PATH [BODY] — one Graph call; prints the answer, stops on a refusal. The token and the body, which can hold a
# person's address, travel on file descriptors, never among the arguments other programs can list.
graph() {
    local answer status body="${3:-}"
    local options=(-sS --max-time 30 -X "$1" -w $'\n%{http_code}' -H 'Content-Type: application/json')
    if [[ -n "$body" ]]; then options+=(--data-binary @-); elif [[ "$1" == POST ]]; then options+=(--data ''); fi
    answer=$(curl "${options[@]}" -H @<(printf 'Authorization: Bearer %s' "$GRAPH_TOKEN") "$GRAPH$2" <<< "$body") || fail "Graph did not answer: $1 ${2%%\?*}"
    status=${answer##*$'\n'}; answer=${answer%$'\n'*}
    [[ "$status" == 2* ]] || fail "$1 ${2%%\?*}: $status $(jq -r '.error | "\(.code): \(.message)"' <<< "$answer" 2>/dev/null)"
    printf '%s\n' "$answer"
}

# change "WHAT" METHOD PATH [BODY] — a Graph call that changes something; in a dry run it is only announced.
change() {
    local what="$1"; shift
    CHANGES=$((CHANGES + 1))
    if [[ "$DRY_RUN" == true ]]; then warn "[dry-run] would $what"; else log "$what"; graph "$@" > /dev/null; fi
}

# done_changing — the last line of every script.
done_changing() {
    if [[ "$DRY_RUN" == true ]]; then ok "$CHANGES change(s) to make"; else ok "$CHANGES change(s) made"; fi
}

# where FILTER — a $filter ready for a path.
where() { jq -rn --arg v "$1" '"$filter=" + ($v | @uri)'; }

# same A B — whether two JSON values are equal, whatever the order of their keys.
same() { [[ "$(jq -S . <<< "$1")" == "$(jq -S . <<< "$2")" ]]; }

# only PATH FILTER FIELDS — the one object the filter finds, as JSON, or nothing. Several are an error: a name is not an id. So is
# a read that failed: taken for "nothing", it would create a second one.
only() {
    local found count
    found=$(graph GET "$1?$(where "$2")&\$select=$3") || exit 1
    count=$(jq '.value | length' <<< "$found")
    [[ "$count" -le 1 ]] || fail "$count objects in $1 where $2: rename or delete the ones that are not this project's"
    jq -c '.value[0] // empty' <<< "$found"
}

# guest EMAIL — the guest with this address, as JSON, or nothing. A Gmail address is found however it is written: taken for nobody,
# a person who was to be removed would keep their account.
guest() {
    local found fields=id,displayName,externalUserState
    if [[ -z "$(jq -rn -L "$ENTRA_FOLDER" --arg e "$1" 'include "gmail"; $e | mailbox // ""')" ]]; then
        only /users "mail eq '${1//\'/\'\'}' and userType eq 'Guest'" "$fields"; return
    fi
    found=$(graph GET "/users?$(where "userType eq 'Guest'")&\$select=mail,$fields&\$top=999") || exit 1
    [[ "$(jq 'has("@odata.nextLink")' <<< "$found")" == false ]] || fail "more than 999 guests: this script compares one page of them"
    found=$(jq -c -L "$ENTRA_FOLDER" --arg e "$1" 'include "gmail"; [.value[] | select((.mail | mailbox) == ($e | mailbox))]' <<< "$found")
    [[ "$(jq length <<< "$found")" -le 1 ]] || fail "$(jq length <<< "$found") guests with the address $1"
    jq -c '.[0] // empty' <<< "$found"
}

# check_email EMAIL — stops on what is not an address.
check_email() { [[ "$1" =~ ^[A-Za-z0-9._%+\'-]+@[A-Za-z0-9.-]+\.[A-Za-z]+$ ]] || fail "not an e-mail address: $1"; }
