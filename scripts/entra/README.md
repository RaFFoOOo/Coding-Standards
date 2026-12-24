# scripts/entra — the sign-in tenant, by script

For an app whose people sign in with Microsoft Entra in a tenant of its own. The names are the project's, in `infra/entra/env.sh`
(copy `env.example.sh`). Needs `az`, `jq` and `curl`, and `az login` once as the tenant's administrator.

| Script | Does |
|---|---|
| `create-app-registrations.sh [--dry-run]` | the API and the web app: what is missing is created, what differs is changed, their permissions are consented to for the whole tenant; prints the ids a deployment needs |
| `configure-tenant.sh [--dry-run]` | who may invite, and what a guest sees; lists the settings only the portal can change |
| `invite-user.sh [--dry-run] [--resend] EMAIL "NAME"` | invites one person, who keeps their own address; NAME lasts until they sign in, then their own account's name replaces it |
| `remove-user.sh [--dry-run] EMAIL` | ends one person's sessions and removes them |

- **Run `--dry-run` first.** A second run must say `0 change(s) made`.
- **The right tenant, always.** Every call uses a token of the account in `env.sh` and stops when it belongs to another tenant; the CLI's
  default account is neither used nor changed.
- **A read that fails stops the script.** Taken for "nothing there", it would create a second registration.
- **Google before Gmail.** Whoever accepts an invitation with an e-mailed code keeps getting codes, so a Gmail address is refused until
  `GOOGLE_SIGN_IN=ready`. Set it only after an invited Gmail address was seen to reach Google: in December 2026 one tenant with Google
  set up as documented still sent codes, and Google worked only from a self-service sign-up page.
- **In a customer tenant, `INVITE_MAIL=false`:** the administrator sends the app's link, the user flow has sign-up switched off, and the app
  passes `domain_hint` so that the first sign-in goes to the right provider. `Google` works, by the name the provider has in the tenant;
  the lower-case `google` of Microsoft's page was refused.
- **A Gmail address is one mailbox however it is written:** capitals, dots and what follows a plus are ignored when a person is looked up.
- **A removed person's open session lasts until its token ends**, about an hour.
