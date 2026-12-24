---
name: new-project
description: Start a new project from a brief — ask what is missing, check the facts, propose hosting, sign-in, data and region with their monthly cost, then create the repository, the Azure resources, the sign-in and the first deploy, and hand over to plan.
---

# new-project

Run it in the hub's checkout: the new repository does not exist yet. Numbered steps, in order. Rules cited by title are in `AGENTS.md`.
**Nothing is created before the Tech Lead approves step 3.**

## 1. The brief
Read the brief file if there is one (`_init.md`, or whatever the Tech Lead points at), then ask only what it leaves open, one question at a time
(*Open Points Are Questions*). It is the Tech Lead's draft: never commit it.

| Ask | It decides |
|---|---|
| What is it, in two sentences, and what must the first version do? | the scope; anything else goes to `backlog/` |
| Who uses it, how many, and who lets them in: themselves, or somebody who invites them? | the sign-in |
| Which addresses do they have: Gmail, work, anything? | the sign-in |
| What does it keep, and for how long? Is any of it about people, and whom do they write to about it? | the data, the logs, the Info page |
| Does it do anything by itself: a timer, a queue, a long job? | the hosting |
| Which systems of somebody else does it call? For each: whose, its public address, how it knows us, what a second identical call does | the riskiest assumption, the backend |
| Can a call move something real: money, a door, a message to a person? | production's stamp, retries, supervised first use |
| How much a month, at most, and on whose account? | everything; the budget alert |
| One environment or two? Who will own it later? | subscriptions, tenants, names |
| Which languages, and which sibling project does it look like? | what is reused |

## 2. The facts, before any proposal
A plan built on an unchecked fact is redone. Check now, and write down what printed it (*Measured Recommendations*).
- **Accounts:** `az account list --all`. Several tenants are signed in on one computer, and some hold another project's production: every script
  names its subscription.
- **Region and tier:** a region can refuse a service or a tier to one subscription and give it to another, so a list of regions proves nothing.
  With the Tech Lead's go-ahead, create the smallest one in the chosen subscription, then delete it.
- **What siblings already have:** `git grep` their code and decision logs for each piece. Reuse in this order: the design system, the hub,
  a sibling's file. State what is new.
- **GitHub:** a private repository has environments, and secrets only `main` can read, on a paid plan only.
- **Versions:** the design system's latest release, the runtime each host really runs.

## 3. The proposal
Read [`choices.md`](choices.md). Present one table and stop for approval:

| Choice | Proposed | A month | Rejected, and why | Way out |
|---|---|---|---|---|

- Rows: hosting, API, sign-in, data, region, environments, logs. A cost says where it comes from, or "not measured".
- **The riskiest assumption** gets a throwaway test on the real host, with its pass mark, before anything is built on it.
- **The Tech Lead's manual steps** go in one list, in order, each saying what it unblocks. Commands come complete: a placeholder gets pasted as it is.
- What waits on another person starts on mocks.

## 4. The repository
```bash
gh repo create <owner>/<app> --private --template <owner>/<hub> --clone
```
1. Delete what only the hub needs: `.agents/standards-hub`, `.agents/skills/new-project/`, and the workflows of a stack it does not use.
2. Fill in `CLAUDE.md`: what it is, the standing facts, the placeholders. Write `project-environment.md`, `.agents/standards-exclude` (each line with
   its reason) and `scripts/standards/project-terms.txt`.
3. `DECISIONS.md`: one entry for each row of step 3. `README.md`: how to run, deploy, and every GitHub setting.
4. The first sync from the hub, `sync.sh <hub> <project>`: it records the commit started from.
5. Settings: `main` protected; a preview's name fixed; each `@scope` package gives the repository read access; the Dependabot secret that reads them.

## 5. Azure and sign-in, by script
Every script has `--dry-run`, names its subscription, and changes nothing on a second run. The Tech Lead runs it, or says yes to each run.
1. `infra/azure/provision.sh`: resource groups, host, logs, **budget alert**. Names follow `naming-azure-resources.md`.
2. The logs keep what step 1 promised: Application Insights' tables keep 90 days unless each is set. Cap the gigabytes a day.
3. Sign-in: `scripts/entra/` with the project's `infra/entra/env.sh`. Its README has the order; `choices.md` §2 has the traps.
4. One real person signs in, twice, before anyone else is invited.

## 6. The first deploy
- Build once. Every address and id comes from the deployment's variables (*Config Separation*); secrets go where the hosting rule says.
- Only a push to `main` produces a package stamped `production`, and only that package touches anything real.
- After the upload, the workflow asks the live site for its version, its environment and its headers.
- Run the riskiest assumption's test here. If it fails, take the way out now.

## 7. Hand over
1. `/adopt-design-system` for the app's shell; the package's `docs/adopting.md` lists what an app defines once.
2. `/plan` for the first sprint. What is still open from steps 3 to 6 becomes its first tasks; the first page goes through the Mockup Gate.
3. **What this start taught goes back to the hub**: a trap to `choices.md`, a rule to its file, in one pull request.
