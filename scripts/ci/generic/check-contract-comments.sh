#!/usr/bin/env bash
# scripts/ci/generic/check-contract-comments.sh — every method of a contract has a comment, so a caller never
# has to read the code behind it.
#
# A contract is what other code depends on instead of a class: an abstract method (TypeScript), a method of an
# interface (C#), a method of a Protocol or an ABC (Python). The comment stands right above it, or is its
# docstring. A method of any other class is not this check's business: its name may say enough.
#
# Reads the tracked files, tests excluded, as text: no compiler and no package is needed.
#
# Exit code: 0 = every contract method has one; 1 = at least one has none.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

python3 - <<'PY'
import re, subprocess, sys

TEST = re.compile(r"\.(spec|testing|d)\.ts$|(^|/)([\w.]*Tests?|tests?|e2e)/|(^|/)test_[^/]*\.py$|Tests?\.cs$")


def documented_above(lines, i, comment_end):
    """Whether the nearest line above i, past attributes, decorators and blanks, ends a comment."""
    i -= 1
    while i >= 0 and (not lines[i].strip() or re.match(r"\s*(\[.*\]|@\w+.*)$", lines[i])):
        i -= 1
    return i >= 0 and re.search(comment_end, lines[i]) is not None


def typescript(lines):
    for i, line in enumerate(lines):
        method = re.match(r"\s*(?:(?:public|protected)\s+)?abstract\s+(?!class\b)([\w$]+)\s*(?:<.*?>)?\s*\(", line)
        if method:
            yield i, method.group(1), documented_above(lines, i, r"\*/\s*$")


def csharp(lines):
    depth, inside, start = 0, None, None
    for i, line in enumerate(lines):
        code = re.sub(r"//.*|\"(?:[^\"\\]|\\.)*\"", "", line)
        if inside is None and re.match(r"\s*(?:(?:public|internal|private|partial)\s+)*interface\s+\w+", code):
            inside = depth
        elif inside is not None and depth == inside + 1 and code.strip():
            if start is None and not re.match(r"\s*[\[{}]", code):
                start = i
            if start is not None and re.search(r"[;{}]\s*$|=>", code):
                method = re.search(r"[\w>\])?]\s+(\w+)\s*(?:<[^()]*?>)?\(", " ".join(lines[start:i + 1]))
                if method:
                    yield start, method.group(1), documented_above(lines, start, r"^\s*///")
                start = None
        depth += code.count("{") - code.count("}")
        if inside is not None and depth <= inside and "}" in code:
            inside, start = None, None


def python(lines):
    contract = False
    for i, line in enumerate(lines):
        if re.match(r"\S", line) and not line.startswith((")", "#")):
            contract = re.match(r"class \w+.*\b(Protocol|ABC)\b", line) is not None
        method = re.match(r"    (?:async )?def ([a-z]\w*)", line) if contract else None
        if method:
            j, opened = i, 0
            while True:
                opened += sum(lines[j].count(c) for c in "([{") - sum(lines[j].count(c) for c in ")]}")
                if opened == 0 and ":" in lines[j].rsplit(")", 1)[-1]:
                    break
                j += 1
            after = next((text for text in lines[j + 1:] if text.strip()), "")
            yield i, method.group(1), re.match(r'\s+[rR]?"""', after) is not None


READERS = {"ts": typescript, "cs": csharp, "py": python}
found, bare = 0, []
for path in subprocess.run(["git", "ls-files", "*.ts", "*.cs", "*.py"], capture_output=True, text=True, check=True).stdout.splitlines():
    if TEST.search(path):
        continue
    try:
        with open(path, encoding="utf-8-sig") as file:
            lines = file.read().splitlines()
    except FileNotFoundError:
        continue  # deleted in the working tree, not staged yet
    for index, name, documented in READERS[path.rsplit(".", 1)[-1]](lines):
        found += 1
        if not documented:
            bare.append(f"  {path}:{index + 1} {name}")

if bare:
    print("::error::check-contract-comments: say what these are for, and what their names and types do not (AGENTS.md §6):")
    print("\n".join(bare))
    sys.exit(1)
print(f"check-contract-comments: {found} contract methods, each with its comment.")
PY
