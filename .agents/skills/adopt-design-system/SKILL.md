---
name: adopt-design-system
description: Take a new version of the shared design-system packages into this app — read every release note in between from the installed package, apply each checklist, render what changed, judge motion on a preview from a release candidate, and open the PR.
---

# adopt-design-system

For an app that consumes the shared design-system packages (`{ds-packages}`, the UI one `{ds-ui}`). A change the app
needs *from* the design system is not this skill: it is a PR in `{ds-repo}` first (its README), then this skill. Rules
cited by title are in `AGENTS.md`.

## 0. The principles this skill checks
The design system is the standard for what every app renders alike; an app adopts it whole and keeps only what is its
own. Each principle has its check in step 5a.

| # | Principle | Why | Check |
|---|---|---|---|
| P1 | **Styles first.** A look that repeats across apps (a table, a card, a badge, spacing) is a partial in the token package, applied with a class. | the iterated rendering is decided once; no app redefines it | guard: no app table styles |
| P2 | **A component only when markup and behaviour are identical across apps and its inputs are few** (`app-language-flags`: 3). Columns, cell content, sorting, paging stay in the app. | a component that takes everything as configuration is harder to use than the markup it hides | step 5a, by hand |
| P3 | **Real names, one exact version.** Every package is installed and imported as `{ds-scope}/<name>`, all at the same exact version. | the packages' peer dependencies resolve real names; they are released and tested together | guard |
| P4 | **No copies.** Flags, text bundles and partials are served or loaded from the package, never copied into the app. | a copy stops receiving fixes | guard (flags); step 5a |
| P5 | **Layers.** tokens and common → ui (presentational) → platform (services, sign-in); ui never imports platform; an app takes platform only with its dependencies. | an app can use the presentational layer without the platform's | the design system's `check-layering.sh` |
| P6 | **Every switch of language is the flags** (`app-language-flags`). | one recognisable control in every app | guard |
| P7 | **Accessibility travels with the style.** A stacked table carries explicit roles (`table`, `rowgroup`, `row`, `columnheader`, `rowheader`, `cell`). | a changed `display` can drop the table's meaning for a screen reader | step 5a; a spec in the app |
| P8 | **A gap is fixed in the design system first**, released as a candidate, then adopted; never worked around in the app. | the next app gets the fix for free | step 5a: the app's own styles, measured |

## 1. Measure what is installed and what is new
```bash
grep -n '{ds-scope}' {webapp}/package.json                                   # the installed version of each package
NODE_AUTH_TOKEN=$(gh auth token) npm view {ds-ui} dist-tags --prefix {webapp}  # latest, and next (a release candidate)
```
All four packages move together; a mixed set is the first thing to fix. A pre-release is taken only for a preview,
pinned exactly.

## 2. Read the documentation of the version you take
Install first, then read it from the package, so it matches the code:
```bash
cd {webapp} && NODE_AUTH_TOKEN=$(gh auth token) npm i <every {ds-scope} package>@^X.Y.Z
ls node_modules/{ds-ui}/docs/releases/            # one note per version
```
- **Every note after the installed version, oldest first.** Copy each note's checklist into the PR body: it is the
  task list. A breaking item names what to rename or remove.
- **`docs/adopting.md`** for each set-up step a note mentions: a partial to `@use`, an icon to register, a service to
  provide, a text bundle to copy.
- **`docs/components/<entry>.md`** for each component the app renders that a note touches: its inputs and outputs,
  every icon it and the components it uses draw, the services it injects, the tokens it reads, its text keys.

A note that is wrong or silent about something the code does is a design-system defect: fix it there (its docs are
generated or checked in CI), never by working around it in the app.

## 3. Branch
Standalone work: `chore/design-system-<X.Y.Z>` from `main`. Inside a sprint: a task branch, as `build` says.

## 4. Apply each checklist, oldest note first
- One commit per note is easiest to review; a rename across many files is its own commit.
- Where the app keeps its own copy of what the design system now ships (a partial's rules, a component), keep only
  what is the app's and load the package's; record the choice in `DECISIONS.md`.
- Register every icon a rendered component draws: an unregistered icon renders nothing and logs an error.

## 5. Check
```bash
cd {webapp} && npx ngc -p tsconfig.app.json --noEmit && npm run lint && npm test -- --watch=false && npm run build
```
Then the app's required-tokens check against the installed `required-tokens.txt`: every token the libraries read is
defined by the app. Report the initial bundle against the last measured number.

## 5a. Principle compliance — the app's status, measured
```bash
bash scripts/ci/generic/check-design-system-use.sh {webapp}     # P1, P3, P4 (flags), P6: exit 1 names each breach
for f in $(find {webapp}/src -name '*.scss'); do echo "$(grep -cvE '^\s*(//|$)' $f) $f"; done | sort -rn   # P8
grep -rn 'data-table--stack' {webapp}/src --include='*.html' | grep -v 'role="table"'                   # P7: empty
```
- Every breach the guard names is fixed in this PR, or is a `backlog/` entry with its measurement (an alias across
  hundreds of imports is its own mechanical PR).
- **P8, by hand:** for each app style file, say what is the app's own (the theme's required tokens, a page's layout)
  and what another app would also need — that part is a design-system PR, not app code.
- **P2, by hand:** for each component the app wraps or copies, count its inputs; a candidate for the design system
  takes few and has the same behaviour in two apps.
- The PR body carries the table: principle, status, the command's output.

## 6. Render it
`RENDER IT LOCALLY BEFORE YOU COMMIT IT` applies to every component a note touched: on the app's specimens page and
on each page that uses it, at 375 and desktop, on two tenants whose fonts differ. Read the rendered DOM — sizes,
overflow, the actual text in both bundles — and require 0 console errors. A component that stages owner edits is
exercised through the real UI.

**Motion, video and anything that moves is judged live, never on screenshots:** take the release candidate
(`X.Y.Z-rc.N`, pinned exactly), deploy the branch to the preview, and send the Tech Lead the steps to try it.

## 7. Approval and PR
Screenshots go to the Tech Lead in the chat; the PR body carries the notes' checklists ticked, the numbers measured
in steps 5–6, and every decision recorded. Merge after the Tech Lead approves what they saw.
