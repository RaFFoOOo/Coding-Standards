#!/usr/bin/env bash
# remove-user.sh [--dry-run] EMAIL — takes one invited person out of the sign-in tenant.
#
# They cannot sign in again. A session already open lasts until its token ends, about an hour. Entra keeps a deleted account
# for 30 days, and an administrator can restore it from Deleted users.

# shellcheck source=graph.sh
source "$(dirname "$0")/graph.sh"
[[ "${1:-}" != --dry-run ]] || { DRY_RUN=true; shift; }
[[ $# -eq 1 ]] || fail "usage: $0 [--dry-run] EMAIL"
EMAIL="$1"
check_email "$EMAIL"
load_project
sign_in

known=$(guest "$EMAIL")
if [[ -z "$known" ]]; then ok "no guest has the address $EMAIL: nothing to do"
else
    id=$(jq -r .id <<< "$known")
    change "end the sessions of $EMAIL" POST "/users/$id/revokeSignInSessions"
    change "remove $EMAIL ($(jq -r .displayName <<< "$known"))" DELETE "/users/$id"
fi
done_changing
