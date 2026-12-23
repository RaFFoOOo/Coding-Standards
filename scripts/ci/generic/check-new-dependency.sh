#!/usr/bin/env bash
# scripts/ci/generic/check-new-dependency.sh — a pull request that adds or removes a package also
# writes the decision: why this package, against which alternative. A version change is not its
# business, nor is a package that only moved between two manifests or two lists of one manifest.
#
# Reads package.json (dependencies, devDependencies), *.csproj and pyproject.toml.
# The diff is the pull request's effective change: its checkout is the merge commit, whose first
# parent is the base (`fetch-depth: 2`). DEPENDENCY_DIFF_RANGE overrides it, `<from>..<to>`.
#
# Exit code: 0 = no package added or removed, or DECISIONS.md changed too; 1 = otherwise.

set -euo pipefail

range="${DEPENDENCY_DIFF_RANGE:-}"
if [[ -z "$range" ]]; then
  if [[ "${GITHUB_EVENT_NAME:-}" != pull_request ]]; then
    echo "check-new-dependency: not a pull request — nothing to check."
    exit 0
  fi
  git rev-parse --verify --quiet HEAD^1 > /dev/null || { echo "::error::check-new-dependency: HEAD has no parent; check out with fetch-depth 2."; exit 1; }
  range="HEAD^1..HEAD"
fi

RANGE="$range" python3 - <<'PY'
import json, os, re, subprocess, sys

old, new = os.environ["RANGE"].split("..")

def git(*args):
    return subprocess.run(["git", *args], capture_output=True, text=True, check=True).stdout

def python_packages(text):
    import tomllib  # Python 3.11, on every runner; imported only where there is a pyproject.toml
    manifest = tomllib.loads(text)
    project = manifest.get("project", {})
    groups = [project.get("dependencies", []), manifest.get("build-system", {}).get("requires", []),
              *project.get("optional-dependencies", {}).values(), *manifest.get("dependency-groups", {}).values()]
    return {re.match(r"[\w.-]+", d).group(0).lower() for group in groups for d in group if isinstance(d, str)}

def packages(ref):
    found = set()
    for path in git("ls-tree", "-r", "--name-only", ref).splitlines():
        name = path.rsplit("/", 1)[-1]
        if not (name in ("package.json", "pyproject.toml") or name.endswith(".csproj")):
            continue
        text = git("show", f"{ref}:{path}")
        if name == "package.json":
            manifest = json.loads(text)
            for section in ("dependencies", "devDependencies"):
                found.update(manifest.get(section, {}))
        elif name.endswith(".csproj"):
            found.update(re.findall(r'<PackageReference\s+Include="([^"]+)"', text))
        else:
            found.update(python_packages(text))
    return found

before, after = packages(old), packages(new)
changes = [f"added {p}" for p in sorted(after - before)] + [f"removed {p}" for p in sorted(before - after)]
if not changes:
    print("check-new-dependency: no package added or removed.")
elif "DECISIONS.md" in git("diff", "--name-only", old, new).splitlines():
    print(f"check-new-dependency: {', '.join(changes)}; DECISIONS.md changed too.")
else:
    print(f"::error::check-new-dependency: {', '.join(changes)}, and DECISIONS.md does not say why. "
          "Write the entry in this pull request: what it is for, and the alternative it was preferred to.")
    sys.exit(1)
PY
