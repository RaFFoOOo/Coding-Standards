#!/usr/bin/env bash
# invite-user.sh [--dry-run] [--resend] EMAIL "NAME" — invites one person into the sign-in tenant with their own address.
#
# With INVITE_MAIL=true Microsoft writes to them and they accept from that e-mail. With false nobody writes: the administrator sends
# the app's own link, and the first sign-in accepts the invitation. A customer tenant needs the second, or the e-mail's link may not
# lead to Google. A person already invited is left alone unless --resend.

# shellcheck source=graph.sh
source "$(dirname "$0")/graph.sh"
RESEND=false
while [[ "${1:-}" == --* ]]; do
    case "$1" in
        --dry-run) DRY_RUN=true ;;
        --resend) RESEND=true ;;
        *) fail "unknown option: $1" ;;
    esac
    shift
done
[[ $# -eq 2 && -n "$2" ]] || fail "usage: $0 [--dry-run] [--resend] EMAIL \"NAME\""
EMAIL="$1"; NAME="$2"
check_email "$EMAIL"
load_project
[[ "${INVITE_URL:-}" == https://* ]] || fail "set INVITE_URL (env.sh) to the app's https address"

# Whoever accepts with an e-mailed code keeps getting codes, even after Google is set up.
if [[ "$(tr '[:upper:]' '[:lower:]' <<< "$EMAIL")" =~ @(gmail|googlemail)\.com$ && "$GOOGLE_SIGN_IN" != ready ]]; then
    fail "Google sign-in is not set up in this tenant: set it up, then put GOOGLE_SIGN_IN=ready in env.sh"
fi
# What Microsoft's e-mail says; unused when it writes none.
: "${INVITE_LANGUAGE:=en-US}" "${INVITE_MESSAGE:=}"
[[ "${INVITE_MAIL:=true}" =~ ^(true|false)$ ]] || fail "INVITE_MAIL is true or false"
sign_in

known=$(guest "$EMAIL")
state=$(jq -r '.externalUserState // "invited"' <<< "${known:-null}")
if [[ -n "$known" && "$state" == Accepted ]]; then ok "$EMAIL is already in: nothing to do"
elif [[ -n "$known" && "$INVITE_MAIL" == false ]]; then ok "$EMAIL was invited and has not signed in yet: send them $INVITE_URL"
elif [[ -n "$known" && "$RESEND" == false ]]; then ok "$EMAIL was invited and has not accepted yet: --resend writes again"
else
    change "invite $EMAIL as $NAME" POST /invitations "$(jq -nc --arg e "$EMAIL" --arg n "$NAME" --arg u "$INVITE_URL" --arg l "$INVITE_LANGUAGE" --arg m "$INVITE_MESSAGE" --argjson mail "$INVITE_MAIL" '{
        invitedUserEmailAddress: $e, invitedUserDisplayName: $n, inviteRedirectUrl: $u, sendInvitationMessage: $mail}
        + if $mail then {invitedUserMessageInfo: {messageLanguage: $l, customizedMessageBody: $m}} else {} end')"
    [[ "$INVITE_MAIL" == true || "$DRY_RUN" == true ]] || ok "send them $INVITE_URL"
fi
done_changing
