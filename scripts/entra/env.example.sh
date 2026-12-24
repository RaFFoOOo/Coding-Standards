#!/usr/bin/env bash
# infra/entra/env.sh — this project's names in its sign-in tenant. No secret. A value exported before a run wins.
# Copy to infra/entra/env.sh and fill in.

: "${ENTRA_TENANT:=}"                       # the tenant's id
: "${ENTRA_ACCOUNT:=}"                      # a subscription in it, as `az account list` shows; the tenant's id when it has none

# --- create-app-registrations.sh
: "${API_APP_NAME:=myapp-api}"              # the API: the audience of a token
: "${SPA_APP_NAME:=myapp-spa}"              # the web app: who signs in
: "${API_SCOPE:=access_as_user}"            # the one permission the web app asks for
: "${API_SCOPE_TEXT:=Use the app as the signed-in person}"
: "${API_TOKEN_CLAIMS:=}"                   # optional claims the API needs in its token, separated by spaces: email
: "${SIGN_IN_AUDIENCE:=AzureADMyOrg}"       # this tenant's members and guests only
: "${SPA_REDIRECT_URIS:=http://localhost:4200}"   # where a sign-in may come back to, separated by spaces
: "${SPA_GRAPH_SCOPES:=openid profile email offline_access}"

# --- configure-tenant.sh
: "${ALLOW_INVITES_FROM:=adminsAndGuestInviters}"
: "${GUEST_USER_ROLE_ID:=2af84b1e-32c8-42b7-82bc-daa82404023b}"   # a guest reads their own profile only (a well-known id)

# --- invite-user.sh
: "${GOOGLE_SIGN_IN:=missing}"              # `ready` once Google is set up as an identity provider of the tenant
: "${INVITE_URL:=}"                         # where an invited person lands
: "${INVITE_MAIL:=true}"                    # false: Microsoft writes to nobody, the administrator sends the app's link
: "${INVITE_LANGUAGE:=en-US}"
: "${INVITE_MESSAGE:=You are invited to use the app.}"   # no straight apostrophe: bash 3.2, a Mac's own, cannot read one here
