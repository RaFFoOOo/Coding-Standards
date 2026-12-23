#!/usr/bin/env bash
# configure-tenant.sh [--dry-run] — who may bring people into the tenant and what a guest sees there.
#
# Changes only what differs from env.sh: a second run changes nothing. A new tenant lets every guest invite others.

# shellcheck source=graph.sh
source "$(dirname "$0")/graph.sh"
[[ $# -eq 0 || ( $# -eq 1 && "$1" == --dry-run ) ]] || fail "usage: $0 [--dry-run]"
[[ $# -eq 0 ]] || DRY_RUN=true
load_project
sign_in

have=$(graph GET /policies/authorizationPolicy)
# setting NAME VALUE — sets one value of the policy when it differs.
setting() {
    local now; now=$(jq -c ".$1" <<< "$have")
    if [[ "$now" == "$2" ]]; then ok "$1: $now"; else change "set $1: $now → $2" PATCH /policies/authorizationPolicy "$(jq -nc --argjson v "$2" "{$1: \$v}")"; fi
}
setting allowInvitesFrom "\"$ALLOW_INVITES_FROM\""
setting guestUserRoleId "\"$GUEST_USER_ROLE_ID\""
setting allowEmailVerifiedUsersToJoinOrganization false
done_changing

cat <<'END'

The Azure CLI may not read or change these; check them in entra.microsoft.com:
  External Identities > All identity providers              Google, when people sign in with it
  External Identities > External collaboration settings     guest self-service sign up: No
  Overview > Properties > Manage security defaults          on makes every person set up a second factor
END
