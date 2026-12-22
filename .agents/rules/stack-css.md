---
paths:
  - "**/*.scss"
---

# Styles — SCSS and design tokens

These are the *Styling* rules from `stack-angular.md` §4; the heading keeps the number, so a §4 citation
about styling lands here. Paths are relative to `{webapp}/src/`.

## 4. Styling

### Tokens

- **Colours are CSS custom properties** (`var(--primary)`), defined in `styles/_theme-variables.scss`.
- **The scales are a separate, framework-free token package** — shape, elevation, type, spacing,
  measure. A value on a scale is a token, never a literal; colours stay out of it.
- **Every theme colour ships with an `-rgb` companion** — `--primary: #79C1B0; --primary-rgb: 121, 193,
  176;` — so transparency is `rgba(var(--primary-rgb), 0.2)`, with no preprocessor function.
- **Layout constants are global and remapped in one media query** — the token package's `base/_layout.scss`
  (`--section-padding`, `--section-title-size`, `--section-gap`, `--section-pad-x`). A component reads
  `var(--section-padding)` and writes no media query of its own for them.
- **[STRICT] Hero tokens stay on hero surfaces.** `--section-title-size` is sized for landing sections;
  an admin, account or detail page sets its own smaller heading size locally.
- **[STRICT] A token that is only ever read is a bug.** A `var(--x, fallback)` whose `--x` is defined
  nowhere always renders the fallback, and looks exactly like a working token until someone changes
  it. Grep for the definition of every `var(--x)` you add.
- **[STRICT] The app sets the design system's values only in its theme file, and only those it documents** as a
  theme's (the UI package's `docs/adopting.md`, *Values a theme may set*). Another stylesheet never writes on `:root`
  nor out-specifies a library's rule: a value the app needs different goes into a design-system release, so the
  libraries and their notes describe the page the app draws. Check:
  `scripts/ci/generic/check-root-overrides.sh`.
- **[STRICT] The app defines every token the shared libraries read.** The token package ships
  `required-tokens.txt`, the libraries' reads with no fallback and no definition of their own; each one gets a
  default in `styles/_theme-variables.scss`, even when the theme overwrites it at runtime, so a first paint and
  every test have a value. A missing one drops every rule that reads it, silently. Check:
  `scripts/ci/generic/check-required-tokens.sh {webapp}` after `npm ci`.

### Shorthands — a token's arity must fit its slot [STRICT]

- **A multi-value token in a single-value property is dropped silently.** `--section-padding` is
  three values (`--section-padding-desktop` in the token package's `base/_layout.scss`), so `top: var(--section-padding)` is discarded.
- **A multi-value token inside a shorthand is worse: valid CSS with the wrong meaning.**
  ```scss
  // ❌ expands to `padding: 0 2rem 3rem 3rem` — top 0, right 2rem, bottom 3rem, LEFT 3rem
  padding: 0 var(--section-padding, 1.5rem);

  // ✅ single-value tokens, one axis at a time
  padding-block: var(--section-gap);
  padding-inline: var(--section-pad-x);
  ```
- **A single-valued token in a shorthand slot is fine:** `padding: var(--space-2) var(--space-4)`. The
  ban is on the token's arity, not on shorthand properties.
- **Verify position and spacing by computed style** (`getComputedStyle`), never by reading the
  authored rule — none of these failures is visible in the source.

### Screen-sized layout [STRICT]

- **`--header-height` is the header's rendered height.** Re-measure it (`getBoundingClientRect`) after
  any change to the header's padding or logo row. It read 70px against a 77px header: every
  screen-sized section ran 7px under the bottom nav, and the sticky filter bar parked under the header.
- **One screen is `--screen-content-height`** (the token package's `base/_layout.scss`): the viewport below the
  header and above the phone's bottom nav. A page carrying the section chips' sticky row sizes anything
  a chip lands on with `--section-screen-height`, the screen minus that row. Never re-derive either
  from `100vh` in a component.
- **A screen-sized block is a `min-height`, never a `height`.** A larger text size or a zoomed page
  wraps its content onto more lines, and a fixed height lets it spill over the section below. Sizes
  that hold text are in `rem`, so they grow with the reader's text size. Check it at 200% text
  (`html { font-size: 200% }`) and at a 206 px-wide viewport (a 412 px phone zoomed to 200%).
- **A bar fixed under the header carries `data-anchor-offset`**: `ScrollRestorationService` adds its
  height to every in-app anchor jump. The page raises `--anchor-scroll-offset` by the same token, so
  a cold `#hash` load lands the same way.
- **A section a chip lands on shows whole**, unless its content alone is longer than a screen. Check it
  by jumping to every chip at 375×690 and 360×640 and reading where the section's last element ends
  against the bottom nav's top.

### One content column, one alignment grammar [STRICT]

- **A page is as wide as the header's row** (`--measure-chrome`). Its text starts `--section-pad-x` inside the row on
  every page, so the column is `--measure-content` and a page container padded with `--section-pad-x` caps at
  `--measure-page`. The token package sets them. A section's ground (`stack-shared-ui.md`, *A page read by scrolling
  alternates*) runs to the view's edges and moves no text. A page never adds a wider container of its own, and a
  component that renders inside a page never brings a second page wrapper (`.owner-workspace`) — that pads the
  column twice.
- **Two things read narrower, centred in the column:** running text (`.paragraph-text`, `--measure-prose`, 75ch, its
  lines left-aligned) and a form (`--measure-form`, 720 px). A page that is one form caps at `--measure-form-page`
  (`.owner-workspace--form`); its breadcrumb and title stand on the form's edge.
- **A breadcrumb lives inside the page container**, its chevron on the content's left edge: one link
  back, so every page with a breadcrumb has its title at the same height. Every page's top is
  `--section-pad-top`, so every page without one does too.
- **Short free text is centred:** titles, intros, one- or two-line notes, empty states.
- **An interactive component keeps its text left and its actions right or below.** This covers
  cards, forms, list rows and any control a user acts on. **A button is as wide as its words**; only a phone's
  bottom bar and a dialog's foot stretch theirs.
- **A phone's page edge is the header's** (`--section-pad-x`, 24 px): content starts under the logo.
- **Check it** by the left edge of every visible block below the title — photo, card, list row, filter bar — against
  the container's content box, and the centre of every paragraph and form against the column's, on two tenants whose
  fonts differ in width, at desktop and at 375. A container check alone passes while the blocks inside it drift. The
  smoke walk asserts it (`e2e/smoke-walk.column.spec.ts`).

### Encapsulation and budget

- **Never hide a whole component with `display: none`** — gate it with `@if`, or it is still built and
  still fetches. CSS hides only inner elements of a component that renders anyway. Full rule:
  `stack-angular.md §2`.
- **Before persisting a new value, check whether CSS can derive it** from tokens that already ship
  (`color-mix()`, `calc()`) — no seed, migration or backend deploy. Full rule: `stack-angular.md §3`.
- **Never `!important`.** Fix the specificity instead.
- **[STRICT] A `:hover` style sits inside `@media (hover: hover)`** — the `hover` mixin
  (the token package's `mixins/_hover.scss`). A phone keeps `:hover` on the last control tapped, so a
  hover colour reads as a button stuck pressed; `:focus-visible` stays outside, for the keyboard.
  Check: `scripts/ci/generic/check-touch-hover.sh`.
- **[STRICT] A component that applies a shared class `@use`s its partial.** View encapsulation emits a
  partial's rules only into components that import it; without the `@use`, the class is silently
  unstyled — right on some surfaces, wrong on the ones missing the import. Example: `.inline-edit-chip`
  from `styles/_inline-edit.scss`. **Exception:** partials that `styles.scss` loads are global and need
  no `@use` — read its `@use` list rather than assuming (`_forms`, `_buttons`, `_status-badge` are global;
  `_shared-sections`, `_inline-edit` are not).
- **[STRICT] Before adding an alignment, spacing or rhythm rule to an existing stylesheet, grep it for
  the decision already recorded there:**
  `grep -n "on purpose\|deliberately\|INTERNALLY\|not on desktop\|stays" <that file>.scss`. A rule
  contradicting one is a regression, and it passes every gate. Full inventory: `stack-angular.md §4a`.
- **[STRICT] Component style budget: 8.5 kB warning, 10 kB error** (`anyComponentStyle`,
  `{webapp}/angular.json:55`). A partial loaded with `@use` counts against its host component, so:
  - shared visual styles for a base element (colour, transition, border, typography) live once in the
    component's root SCSS; partials hold layout-only overrides (size, spacing, flex or grid context);
  - never duplicate a block across two partials the same component loads — it is the main cause of
    breaches.
