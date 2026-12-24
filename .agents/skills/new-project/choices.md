# The choices, with what each costs and where it bites

Each line comes from a project that did it. "Not measured" means nobody has: look the price up and say so. Prices and regions change, so check
the ones the proposal rests on again.

## 1. Hosting

| The app | Take | A month | Where it bites |
|---|---|---|---|
| pages only | Static Web Apps, Free | none | its only European region takes no new Azure customer (`stack-azure-swa.md` §6) |
| pages, and an API that only answers requests and holds few secrets | the same, with its managed API | none | first call after a pause: about 2 s. No timer, no identity, 45 s a request |
| … and a timer, a queue, or a resource reached by identity | Static Web Apps and a Function App of its own | storage, and calls beyond the free ones: not measured | CORS; every preview calls the one API; linking the two needs the Standard plan |
| another language or a long-running process | Container Apps, one for the pages and one for the API | not measured | not offered in every region |
| a host somebody else will choose | containers, and `stack-portability.md` | theirs | nothing of Azure's in the code |

**A new customer refused in a region** can still use a subscription Azure already serves there: the host lives in it, and the accounts, the logs and the
budget in the project's own. Say who can see what, and what moving it later would take.

## 2. Sign-in

| Who comes in | Take | Where it bites |
|---|---|---|
| nobody | no sign-in | — |
| anybody, by themselves | a customer tenant, with Google | who may do what is the app's to decide, on the server |
| only the invited, many with Gmail | a customer tenant with sign-up **switched off**, and invitations | the first sign-in must go straight to Google (below) |
| only the invited, with work or Microsoft accounts | a workforce tenant, and guests | a Gmail guest gets a code by e-mail again and again, even with Google set up as documented |

- **A customer tenant** is made from a paid subscription, is free up to 50,000 people a month, and holds no subscription itself. **A workforce
  tenant** comes with a new Microsoft account's Azure sign-up; an account that has one already needs a licence to make another.
- **Straight to Google:** the app sends `domain_hint` with the provider's name in the tenant, `Google`. Microsoft's page writes it in lower case,
  which was refused. Without the hint the invitation is tied to codes.
- **Keep a second way in** for whoever has no Google account.
- **The name given in an invitation** is replaced by the one in the person's own account at their first sign-in.
- **A new tenant lets everybody invite**, guests included, and asks everyone for an authenticator app (security defaults). `configure-tenant.sh` closes the
  first; the second is switched off by hand, after the administrator's own account has a second factor.
- **One Google Cloud project for each app.** Its owners can change later and the client stays as it is, so it may start on a person's
  account. Google shows the sign-in's address and not the app's name; its brand verification, not tried yet, may change that. A button for
  Google follows Google's own rules.

## 3. Data

| It keeps | Take | Where it bites |
|---|---|---|
| a short list that changes a few times a year | a file in the repository, packed with the API | each change is a pull request and a deploy |
| a secret for each entry of such a list | one GitHub secret each, written into production's package | a new one needs a deploy |
| records people create or change | PostgreSQL or Azure SQL, reached by identity | the smallest tier is refused in some regions, by subscription: create one before naming the region. Not measured |
| files | Blob Storage, read through short-lived links | the links expire in an open tab |

Do not add a database for what a file can hold. Add one as soon as two people can change the same thing.

## 4. Money

- **Agree on a figure first**, then a budget alert on the subscription at a low and at the full amount. A budget warns; it does not stop anything.
- **The free allowances are per subscription or per account**, so two projects in one share them.
- **An optimisation that crosses no billing unit is worth nothing.**

## 5. Somebody else's system

Ask its owner, in one message: the public address; who may call it (filters by address or country: some hosts have no fixed one); how a caller proves itself;
what a second identical call within seconds does; how to try it without consequences. Put it behind an interface with a mock, call it from one
place, give it a time limit, and never repeat by yourself a call that moves something.
