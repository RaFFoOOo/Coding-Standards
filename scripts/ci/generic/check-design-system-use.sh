#!/usr/bin/env bash
# scripts/ci/generic/check-design-system-use.sh — fail when an app uses the shared design system against its principles.
#
# The design system is the standard for what every app renders alike: the app takes its packages whole, at one
# version, by their real names, and keeps no copy of what they ship (the adopt-design-system skill, "Principles").
# Each check below is one principle a reader can verify by hand; the script makes the status repeatable in any
# repository, so an app adopting a new version sees what it has drifted from.
#
# Usage: check-design-system-use.sh <webapp-dir>   (the folder with package.json and .npmrc; after `npm ci`)
# The packages' scope is read from the app's .npmrc (`@scope:registry=…`).
# Exit code: 0 = every principle holds; 1 = at least one does not, each printed with what to do.

set -uo pipefail

app="${1:?usage: check-design-system-use.sh <webapp-dir>}"
scope=$(grep -oE '^@[a-z0-9-]+:registry' "$app/.npmrc" 2>/dev/null | head -1 | cut -d: -f1)
[ -n "$scope" ] || { echo "::error::check-design-system-use: no '@scope:registry=' line in $app/.npmrc"; exit 1; }

fail=0
problem() { echo "::error::check-design-system-use: $1"; fail=1; }

# The app's dependencies on the scope, as "name<TAB>spec": the real name, or an alias's target.
deps=$(node -e '
  const p = require(require("path").resolve(process.argv[1], "package.json"));
  const all = { ...p.dependencies, ...p.devDependencies };
  for (const [name, spec] of Object.entries(all)) {
    const alias = /^npm:(@[^@]+)@(.+)$/.exec(spec);
    const pkg = alias ? alias[1] : name;
    if (pkg.startsWith(process.argv[2] + "/")) console.log([name, pkg, alias ? alias[2] : spec].join("\t"));
  }' "$app" "$scope") || { echo "::error::check-design-system-use: cannot read $app/package.json"; exit 1; }
[ -n "$deps" ] || { echo "check-design-system-use: no $scope package in $app/package.json"; exit 0; }

# 1. Real names: a peer dependency between the packages resolves the real name, never an alias.
while IFS=$'\t' read -r name pkg spec; do
    [ "$name" = "$pkg" ] || problem "$name installs $pkg under an alias: install and import it as $pkg"
done <<< "$deps"

# 2. One exact version for every package: they are released together and tested together.
versions=$(cut -f3 <<< "$deps" | sort -u)
grep -qE '^[\^~]' <<< "$versions" && problem "a range is not a version: pin each $scope package exactly ($(paste -sd' ' - <<< "$versions"))"
[ "$(wc -l <<< "$versions")" -eq 1 ] || problem "the packages are at different versions: $(paste -sd' ' - <<< "$versions")"

# 3. No copy of what the packages ship: flags, bundles and partials are served or loaded from the package.
for shipped in "$app/node_modules/$scope"/*/flags/*.svg; do
    [ -e "$shipped" ] || continue
    copy=$(find "$app/src" "$app/public" -name "$(basename "$shipped")" -path '*flags*' 2>/dev/null | head -1)
    [ -z "$copy" ] || problem "$copy copies the package's flag: serve $(dirname "${shipped#"$app/"}") as assets/flags"
done

# 4. Tables are the token package's base/data-table, not the app's own table styles.
if [ -f "$app/node_modules/$scope/tokens-scss/base/_data-table.scss" ]; then
    own=$(grep -rlE 'border-collapse' "$app/src" --include='*.scss' --include='*.css' 2>/dev/null)
    [ -z "$own" ] || problem "a table styled by the app ($(paste -sd' ' - <<< "$own")): use .data-table and its modifiers"
fi

# 5. More than one language: the switch is the flags (app-language-flags, or app-language-menu layout="flags").
languages=$(find "$app/src" "$app/public" -path '*assets/i18n/*.json' -not -path '*/i18n/*/*' 2>/dev/null | wc -l) ; languages=$((languages))
if [ "$languages" -gt 1 ] && ! grep -rqE 'app-language-flags|layout="flags"' "$app/src" --include='*.html' 2>/dev/null; then
    problem "$languages languages and no flags: switch language with app-language-flags"
fi

# 6. A button is as wide as its words: no app style stretches a .btn. A phone's bottom bar and a dialog's foot are the
#    packages' own; a pair stacked on a phone is .is-stacked on the packages' row.
stretched=$(find "$app/src" -name '*.scss' -print0 | xargs -0 node -e '
  for (const file of process.argv.slice(1)) {
    const text = require("fs").readFileSync(file, "utf8").replace(/\/\*[^]*?\*\//g, c => c.replace(/[^\n]/g, " ")).replace(/(^|\s)\/\/.*$/gm, "");
    const open = []; let from = 0;
    for (let i = 0; i < text.length; i++) {
      if (text[i] === "#" && text[i + 1] === "{") { i = text.indexOf("}", i); continue; }
      if (!"{};".includes(text[i])) continue;
      const part = text.slice(from, i).trim(); from = i + 1;
      const selector = open.filter(s => !s.startsWith("@")).at(-1) ?? "";
      const onButton = selector.split(",").some(s => /\.btn(--[a-z-]+)?(:[a-z-]+(\(.*\))?)*$/.test(s.trim()));
      if (text[i] !== "{" && onButton && /^(width|inline-size):\s*100%|^flex:\s*1\b|^flex-grow:\s*[1-9]/.test(part))
        console.log(file + ":" + text.slice(0, i).split("\n").length + " (" + part + ")");
      if (text[i] === "{") open.push(part); else if (text[i] === "}") open.pop();
    }
  }') || problem "cannot read the app's styles"
[ -z "$stretched" ] || problem "a button stretched past its words: $(paste -sd' ' - <<< "$stretched")"

# 7. On or off is the packages' toggle, never a checkbox: in a template, inline ones included. Tests may write one.
checkboxes=$(grep -rnE "type=[\"']checkbox[\"']" "$app/src" --include='*.html' --include='*.ts' --exclude='*.spec.ts' 2>/dev/null | cut -d: -f1,2)
[ -z "$checkboxes" ] || problem "a checkbox ($(paste -sd' ' - <<< "$checkboxes")): an on/off choice is app-toggle-field, or app-toggle-switch in a row of its own"

if [ "$fail" -eq 0 ]; then
    echo "check-design-system-use: $(wc -l <<< "$deps" | tr -d ' ') $scope packages at $(head -1 <<< "$versions"), real names, no copies, shared tables, flags, buttons as wide as their words, toggles"
fi
exit "$fail"
