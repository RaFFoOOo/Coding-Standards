---
paths:
  - "**/staticwebapp.config.json"
  - ".github/workflows/*deploy*"
  - ".github/workflows/*swa*"
  - ".github/actions/deploy-static-web-app/**"
  - "infra/azure/**"
  - "scripts/azure-setup/**"
---

# Azure Static Web Apps — hosting rules

Each number was measured on a Free app in West Europe with a .NET 10 isolated API, unless a line says otherwise.

## 1. Which API: the managed one, or a Function App of its own

| | Managed functions | Separate Function App |
|---|---|---|
| Cost and parts | none, one resource, one address | a Function App, its storage, CORS |
| Triggers | HTTP only: no timer, no queue | all |
| Identity | none: a secret travels in the package (§3) | managed identity, Key Vault |
| A request may take | 45 s, says Microsoft | the plan's limit |
| The caller's token | in a header of your own (§2) | `Authorization` |
| A preview | gets its own copy of the API | calls the one there is |

- **Managed functions suit an API that only answers requests and holds few secrets.** One timer, one queue or one resource reached by
  identity decides for the Function App.
- **Keep the way out open:** the token's header and the API's address are configuration on both sides, so moving changes no code.

## 2. What the platform does to a request [STRICT]
- **`Authorization` is replaced** by a token of the platform's on every call to the managed API. Send the user's in a header of your own,
  such as `X-Custom-Authorization`: 1,929 characters arrived unchanged. An API that read `Authorization` would check the wrong token.
- **The caller's address is the second entry from the end of `X-Forwarded-For`**, with its port. The first is whatever the caller wrote:
  a rate limit keyed on it is no limit.
- **Several copies of the API run at once**, two under light use. A lock, a counter or a cache in memory holds for one copy: a rule that
  must hold for everyone belongs to the system that does the work.

## 3. Previews [STRICT]
- **A preview receives production's app settings**, secrets included. The API cannot know where it runs from a setting: the deploy
  writes the environment into the package (`-p:DeployEnvironment=…`), and only a package stamped `production` may touch the real world.
- **A named environment keeps its address** (`deployment_environment: preview`); a `pull_request` run gets a new one each time, which
  a sign-in registration cannot list.
- **A secret the API needs is written into production's package by the deploy job**, one GitHub secret each, and not into app settings: a
  package is never copied to a preview, and the deployment token cannot write settings. Write it after the artifact is downloaded, so no
  artifact holds it; check it before the upload, because an API that refuses it at start-up is an outage; keep the secrets in a
  GitHub environment that only `main` may deploy to.
- **The artifact's name carries the stamp**, so a deploy cannot take another environment's package, and the check after it reads the
  stamp back from the live API.

## 4. The first call
| The API | First call | The next ones |
|---|---|---|
| just deployed | 3.4 to 4.0 s | 0.18 s |
| switched off: some minutes, one hour, five and a half hours | 1.8 to 2.0 s | 0.2 s |

- **It is switched off 21 to 26 minutes after its last call**, and nothing can keep it awake: it has no timer. A longer pause adds nothing.
- **Load what the page needs on opening**, so the wait rarely falls on a tap.
- **The first request to a sleeping API can be missing from `AppRequests`.** An event the API writes itself was there: count those, not requests.

## 5. Headers and sign-in
- **`staticwebapp.config.json` sets the headers of the pages**, the API sets its own. Serve `/config.json` with `no-store`.
- **Let the app's own page into its own frame**: `X-Frame-Options: SAMEORIGIN`, `frame-ancestors 'self'`, and `frame-src 'self'` with the
  sign-in's address. MSAL renews a session in a hidden frame that comes back to the app; refused, whoever returns after 24 hours waits
  10.4 s and signs in by hand.
- **Exclude files from the fallback** (`navigationFallback.exclude`), so a missing script is a 404 and not the app's page.

- **Files named after their content are kept for a year.** Without a rule the platform asks for every file again after 30 seconds. One rule
  for each beginning (a `*` is allowed only at the end): `{ "route": "/chunk-*", "headers": { "Cache-Control": "public, max-age=31536000,
  immutable" } }`, and the same for `/styles-*`. Not `/main-*` when the deploy writes values into it: the name would stay and the content change.
- **`navigationFallback.exclude` lists the files' endings** (`/*.js`, `/*.css`): without it a missing file answers with the page and a 200, and an
  open page fails on it instead of recovering. A missing file is a 404 with no year-long rule: measured.

## 6. Deploying
- **`.github/actions/deploy-static-web-app`** uploads a built app, its whole `config.json` and, when there is one, a published API. It
  stops when the API's hidden `.azurefunctions/` is missing: the host would start and find no function.
- **One deployment token opens every environment.** A workflow that may deploy a preview could deploy production: decide the
  environment by one expression that only a push to `main` turns into `production`.
- **After the upload, ask the site** until the new version answers: files spread for some seconds, during which a new one can be a 404.
- **A deploy replaces every file, and pages open at that moment still ask for the old ones.** Give the step `live-url`: it adds the live version's
  files to the new build (`scripts/deploy/keep-live-files.sh`), 2 to 3 s for 90 files. Only the live version's, so the site does not grow at each deploy.
- **A deploy without an API does not switch the old one off at once:** it still answered minutes later, while Azure listed no function.
- **On a Mac with Apple silicon the SWA CLI's uploader does not run:** use Microsoft's image, `mcr.microsoft.com/appsvc/staticappsclient`, on
  `linux/amd64`.
- **West Europe is the only European region and takes no new customer.** A tenant that already has resources there is served; a new one is
  refused when it creates the first resource (`https://aka.ms/locationineligible`). Check before planning a new subscription.
