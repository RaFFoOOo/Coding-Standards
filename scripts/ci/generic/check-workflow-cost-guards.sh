#!/usr/bin/env bash
# scripts/ci/generic/check-workflow-cost-guards.sh — fail on a workflow that bills for a superseded run, or whose cost
# setting silently removes a gate. Pure bash and python3 with PyYAML, which GitHub's Ubuntu images carry.
#
#   RULE 1 — a draft-skip REQUIRES `ready_for_review`.
#     A heavy job or step skipped while a PR is a draft never runs at all unless the workflow also
#     listens for `ready_for_review`, because that type is NOT in `pull_request`'s default set
#     (`opened`, `synchronize`, `reopened`). Getting this wrong does not fail loudly: it silently
#     deletes the gate.
#
#   RULE 2 — a `pull_request`-triggered job that runs on a runner MUST cancel superseded runs.
#     Without `concurrency: cancel-in-progress`, three pushes in a minute bill three whole minutes
#     to answer the same question three times. GitHub bills each JOB rounded up to a whole minute.
#     Declared on the job or for the whole workflow, it cancels the same run.
#
#   RULE 3 — a `runs-on:` EXPRESSION must keep a GitHub-hosted fallback.
#     `runs-on: ${{ inputs.runner }}` evaluates to an empty string on any event that supplies no
#     input, and an empty runs-on is a hard workflow error. Every expression must name
#     `ubuntu-latest` as its fallback so the automatic path is always GitHub-hosted.
#
#   RULE 4 — a workflow offering a `runner` choice must FORWARD it to every reusable workflow.
#     Forget the forward and the dispatch appears to work while the called half silently keeps
#     billing GitHub minutes.
#
#   RULE 5 — a job gated on a push-scope reads THAT scope's answer about ITS OWN inputs.
#     A scope instance names the job it answers for in `tested-job`. A job gated on another job's
#     scope inherits that job's prefixes and runs on changes it does not read.
#
# Exit code: 0 = every rule holds; 1 = at least one does not, each printed with its fix.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
WF_DIR=".github/workflows"
[ -d "$WF_DIR" ] || { echo "no $WF_DIR — nothing to check."; exit 0; }

python3 - "$WF_DIR" <<'PY'
import sys, pathlib, yaml

wf_dir = pathlib.Path(sys.argv[1])
files = sorted(wf_dir.glob('*.yml')) + sorted(wf_dir.glob('*.yaml'))
failures = []
checked_jobs = 0

def pr_trigger(doc):
    """Return the pull_request trigger's settings, {} when it has none, or None without the trigger.
    `on:` parses as True in YAML 1.1, and may be a mapping, a list or one name."""
    on = doc.get('on', doc.get(True))
    if isinstance(on, dict):
        return (on['pull_request'] or {}) if 'pull_request' in on else None
    return {} if on == 'pull_request' or (isinstance(on, list) and 'pull_request' in on) else None

for f in files:
    text = f.read_text()
    try:
        doc = yaml.safe_load(text) or {}
    except Exception as e:
        failures.append(f"{f}: unparseable YAML — {type(e).__name__}: {e}")
        continue

    # ── RULE 1 ──────────────────────────────────────────────────────────────────────────────
    # Look at the raw text: the marker can sit on a job `if:` or a step `if:`, at any depth.
    uses_draft_skip = ('pull_request.draft !=' in text) or ('pull_request.draft ==' in text)
    if uses_draft_skip:
        pr = pr_trigger(doc)
        if pr is None:
            failures.append(
                f"{f}: gates on `pull_request.draft` but has no `pull_request:` trigger — "
                f"the field is null outside pull_request events, so the gate is inert.")
        else:
            types = (pr or {}).get('types') or []
            if 'ready_for_review' not in types:
                failures.append(
                    f"{f}: skips work on draft PRs but its `pull_request:` trigger does not list "
                    f"`ready_for_review` (types: {types or 'DEFAULT [opened, synchronize, reopened]'}).\n"
                    f"       Taking the PR out of draft would fire NO run, so the skipped work "
                    f"would never run at all.\n"
                    f"       Fix: types: [opened, synchronize, reopened, ready_for_review]")

    # ── RULE 2 ──────────────────────────────────────────────────────────────────────────────
    if pr_trigger(doc) is None:
        continue

    def cancels(conc):
        return isinstance(conc, dict) and conc.get('cancel-in-progress') is True

    whole_workflow_cancels = cancels(doc.get('concurrency'))
    for name, job in (doc.get('jobs') or {}).items():
        if not isinstance(job, dict) or 'runs-on' not in job:
            continue  # `uses:` jobs inherit the caller's concurrency
        checked_jobs += 1
        if not whole_workflow_cancels and not cancels(job.get('concurrency')):
            failures.append(
                f"{f}: job `{name}` is pull_request-triggered and runs on a runner, but does not "
                f"cancel superseded runs.\n"
                f"       Fix: concurrency: {{ group: <name>-${{{{ github.ref }}}}, cancel-in-progress: true }}")


# ── RULES 3 & 4 ─────────────────────────────────────────────────────────────────────────────
for f in files:
    try:
        doc = yaml.safe_load(f.read_text()) or {}
    except Exception:
        continue  # already reported above
    jobs = doc.get('jobs') or {}

    for name, job in jobs.items():
        if not isinstance(job, dict):
            continue
        ro = str(job.get('runs-on', ''))
        if '${{' in ro and 'ubuntu-latest' not in ro:
            failures.append(
                f"{f}: job `{name}` has an expression `runs-on:` with no GitHub-hosted fallback.\n"
                f"       {ro}\n"
                f"       An expression that resolves to an empty string is a hard workflow error, "
                f"and the automatic path must always land on GitHub-hosted.")

    # ── RULE 5 ──────────────────────────────────────────────────────────────────────────────
    scopes = {n: str((j.get('with') or {}).get('tested-job', '')) for n, j in jobs.items()
              if isinstance(j, dict) and 'shared-push-scope.yml' in str(j.get('uses', ''))}
    for name, job in jobs.items():
        if not isinstance(job, dict) or name in scopes:
            continue
        own = {name, str(job.get('name', ''))}
        for scope, answers_for in scopes.items():
            if f'needs.{scope}.outputs.touched' in str(job.get('if', '')) and answers_for not in own:
                failures.append(
                    f"{f}: job `{name}` is gated on `{scope}`, which answers for `{answers_for or '(no tested-job)'}`.\n"
                    f"       It inherits that job's prefixes, so it runs on changes it does not read.\n"
                    f"       Fix: give `{name}` its own shared-push-scope call with its own prefixes and "
                    f"`tested-job: {job.get('name', name)}`.")

    on = doc.get('on', doc.get(True))
    wd = (on or {}).get('workflow_dispatch') if isinstance(on, dict) else None
    offers_runner = isinstance(wd, dict) and 'runner' in (wd.get('inputs') or {})
    if not offers_runner:
        continue
    for name, job in jobs.items():
        if not isinstance(job, dict):
            continue
        uses = str(job.get('uses', ''))
        if not uses.startswith('./.github/workflows/'):
            continue
        if 'runner' not in (job.get('with') or {}):
            failures.append(
                f"{f}: job `{name}` calls `{uses}` but does not forward `runner:`.\n"
                f"       The dispatch would appear to work while this half silently stayed on "
                f"GitHub-hosted and kept billing minutes.")

print(f"check-workflow-cost-guards: scanned {len(files)} workflow file(s), "
      f"{checked_jobs} pull_request runner job(s).")
if failures:
    print("\n".join(f"::error::{m}" for m in failures), file=sys.stderr)
    sys.exit(1)
print("  rule 1 (draft-skip implies ready_for_review): OK")
print("  rule 2 (pull_request runner jobs cancel superseded runs): OK")
print("  rule 3 (runs-on expressions keep a GitHub-hosted fallback): OK")
print("  rule 4 (a runner choice is forwarded to every reusable call): OK")
print("  rule 5 (each scope-gated job has its own scope): OK")
PY
