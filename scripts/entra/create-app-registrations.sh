#!/usr/bin/env bash
# create-app-registrations.sh [--dry-run] — the API's and the web app's registrations in the sign-in tenant.
#
# Finds each by name, creates what is missing and changes only what differs from env.sh: a second run changes nothing. It
# consents for the whole tenant to exactly the permissions the web app asks for, so nobody meets a consent screen. No secret:
# the web app signs in with PKCE, the API only checks tokens. Prints the values the deployment needs.

# shellcheck source=graph.sh
source "$(dirname "$0")/graph.sh"
[[ $# -eq 0 || ( $# -eq 1 && "$1" == --dry-run ) ]] || fail "usage: $0 [--dry-run]"
[[ $# -eq 0 ]] || DRY_RUN=true
load_project
sign_in

# created WHAT PATH BODY — creates an object and prints it. A new registration takes a few seconds to be known everywhere, and
# Graph refuses what refers to it until then; a refused call created nothing, so it is safe to ask again.
created() {
    local answer
    log "$1"
    for _ in 1 2 3 4 5; do
        if answer=$(graph POST "$2" "$3" 2>/dev/null); then printf '%s\n' "$answer"; return; fi
        sleep "${ENTRA_WAIT:-4}"
    done
    graph POST "$2" "$3"
}

# registration NAME BODY — sets APP_ID to the registration's application id and SP_ID to its service principal's id, creating
# what is missing. In a dry run a missing one leaves both empty.
registration() {
    local app sp
    app=$(only /applications "displayName eq '$1'" appId)
    if [[ -z "$app" ]]; then
        CHANGES=$((CHANGES + 2))
        APP_ID=""; SP_ID=""
        [[ "$DRY_RUN" == false ]] || { warn "[dry-run] would create $1 and its service principal"; return 0; }
        app=$(created "create $1" /applications "$2")
        APP_ID=$(jq -r .appId <<< "$app")
        sp=$(created "create the service principal of $1" /servicePrincipals "$(jq -nc --arg a "$APP_ID" '{appId:$a}')")
        SP_ID=$(jq -r .id <<< "$sp")
        return 0
    fi
    APP_ID=$(jq -r .appId <<< "$app")
    sp=$(only /servicePrincipals "appId eq '$APP_ID'" id)
    if [[ -z "$sp" ]]; then
        CHANGES=$((CHANGES + 1)); SP_ID=""
        [[ "$DRY_RUN" == false ]] || { warn "[dry-run] would create the service principal of $1"; return 0; }
        sp=$(created "create the service principal of $1" /servicePrincipals "$(jq -nc --arg a "$APP_ID" '{appId:$a}')")
    fi
    SP_ID=$(jq -r .id <<< "$sp")
}

# settle NAME APP_ID WANTED SHAPE — changes the registration when what SHAPE reads from it is not WANTED.
settle() {
    local have
    have=$(graph GET "/applications(appId='$2')" | jq -c "$4")
    if same "$have" "$3"; then ok "$1: as it should be"; else change "set up $1" PATCH "/applications(appId='$2')" "$3"; fi
}

# consent WHAT RESOURCE_SP SCOPES — the tenant's consent for the web app to use these permissions of a resource.
consent() {
    local grant have
    grant=$(graph GET "/oauth2PermissionGrants?$(where "clientId eq '$SPA_SP' and resourceId eq '$2' and consentType eq 'AllPrincipals'")" | jq -c '.value[0] // empty')
    have=$(jq -r '.scope // ""' <<< "${grant:-null}" | xargs -n1 2>/dev/null | sort | xargs)
    if [[ "$have" == "$(xargs -n1 <<< "$3" | sort | xargs)" ]]; then ok "consent to $1: $have"
    elif [[ -n "$grant" ]]; then change "consent to $1: $3" PATCH "/oauth2PermissionGrants/$(jq -r .id <<< "$grant")" "$(jq -nc --arg s "$3" '{scope:$s}')"
    else change "consent to $1: $3" POST /oauth2PermissionGrants "$(jq -nc --arg c "$SPA_SP" --arg r "$2" --arg s "$3" '{clientId:$c, consentType:"AllPrincipals", resourceId:$r, scope:$s}')"
    fi
}

registration "$API_APP_NAME" "$(jq -nc --arg n "$API_APP_NAME" --arg a "$SIGN_IN_AUDIENCE" '{displayName:$n, signInAudience:$a, api:{requestedAccessTokenVersion:2}}')"
API_ID="$APP_ID"; API_SP="$SP_ID"
registration "$SPA_APP_NAME" "$(jq -nc --arg n "$SPA_APP_NAME" --arg a "$SIGN_IN_AUDIENCE" '{displayName:$n, signInAudience:$a}')"
SPA_ID="$APP_ID"; SPA_SP="$SP_ID"

if [[ -z "$API_SP" || -z "$SPA_SP" ]]; then
    warn "[dry-run] would set up both and consent to their permissions; the count below grows once they exist"
    done_changing
    exit 0
fi

# --- The API: an audience with one permission. A scope that exists keeps its id: Graph refuses to replace an enabled one.
SCOPE_ID=$(graph GET "/applications(appId='$API_ID')" | jq -r --arg v "$API_SCOPE" '[.api.oauth2PermissionScopes[]? | select(.value == $v) | .id][0] // empty')
[[ -n "$SCOPE_ID" ]] || SCOPE_ID=$(uuidgen | tr '[:upper:]' '[:lower:]')
# shellcheck disable=SC2016 # the $ belong to jq
settle "$API_APP_NAME" "$API_ID" \
    "$(jq -nc --arg id "$API_ID" --arg s "$SCOPE_ID" --arg v "$API_SCOPE" --arg t "$API_SCOPE_TEXT" --arg a "$SIGN_IN_AUDIENCE" --arg c "$API_TOKEN_CLAIMS" '{
        signInAudience: $a, identifierUris: ["api://\($id)"],
        api: {requestedAccessTokenVersion: 2, oauth2PermissionScopes: [{id: $s, value: $v, type: "User", isEnabled: true,
            adminConsentDisplayName: $t, adminConsentDescription: $t, userConsentDisplayName: $t, userConsentDescription: $t}]},
        optionalClaims: {accessToken: [$c | split(" ")[] | select(. != "") | {name: ., essential: false}]}}')" \
    '{signInAudience, identifierUris,
      api: {requestedAccessTokenVersion: .api.requestedAccessTokenVersion, oauth2PermissionScopes: [.api.oauth2PermissionScopes[]? | {id, value, type, isEnabled,
          adminConsentDisplayName, adminConsentDescription, userConsentDisplayName, userConsentDescription}]},
      optionalClaims: {accessToken: [.optionalClaims.accessToken[]? | {name, essential}]}}'

# --- The web app: a single-page application. Graph's own scopes are read by name, never typed as ids.
GRAPH_SP=$(graph GET "/servicePrincipals(appId='$GRAPH_APP_ID')?\$select=id,oauth2PermissionScopes")
GRAPH_SCOPES=$(jq -c --arg want "$SPA_GRAPH_SCOPES" '[.oauth2PermissionScopes[] | select(.value as $v | $want | split(" ") | index($v)) | {id, type: "Scope"}] | sort_by(.id)' <<< "$GRAPH_SP")
[[ $(jq length <<< "$GRAPH_SCOPES") -eq $(wc -w <<< "$SPA_GRAPH_SCOPES") ]] || fail "Graph lacks one of: $SPA_GRAPH_SCOPES"
# shellcheck disable=SC2016 # the $ belong to jq
settle "$SPA_APP_NAME" "$SPA_ID" \
    "$(jq -nc --arg a "$SIGN_IN_AUDIENCE" --arg uris "$SPA_REDIRECT_URIS" --arg api "$API_ID" --arg s "$SCOPE_ID" --arg g "$GRAPH_APP_ID" --argjson gs "$GRAPH_SCOPES" '{
        signInAudience: $a, spa: {redirectUris: ($uris | split(" ") | sort)},
        requiredResourceAccess: ([{resourceAppId: $api, resourceAccess: [{id: $s, type: "Scope"}]}, {resourceAppId: $g, resourceAccess: $gs}] | sort_by(.resourceAppId))}')" \
    '{signInAudience, spa: {redirectUris: ([.spa.redirectUris[]?] | sort)},
      requiredResourceAccess: ([.requiredResourceAccess[]? | {resourceAppId, resourceAccess: (.resourceAccess | sort_by(.id))}] | sort_by(.resourceAppId))}'

consent "$API_APP_NAME" "$API_SP" "$API_SCOPE"
consent "Microsoft Graph" "$(jq -r .id <<< "$GRAPH_SP")" "$SPA_GRAPH_SCOPES"
done_changing

cat <<END

For the deployment (no secret):
  tenant             $ENTRA_TENANT
  API's client id    $API_ID
  web app's client id  $SPA_ID
  scope              api://$API_ID/$API_SCOPE
END
