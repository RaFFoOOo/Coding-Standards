---
paths:
  - "**/*.html"
  - "**/src/app/shared/components/**"
  - "**/projects/ui/**"
  - "**/base/_forms.scss"
  - "**/base/_buttons.scss"
---

# Shared UI — primitives, controls, overlays and form layout

These are `stack-angular.md` §4 (*Iconography* and the shared-component rules), §4a, §11 and §14; the
headings keep the numbers, so those citations land here. Paths are relative to `{webapp}/src/app/`.

**Current iPhone conventions are the reference for every interface choice** (Apple's Human Interface Guidelines): look up
what iOS does for the element before drawing it, and where a page departs from it, write the reason. *(unenforced — the
Mockup Gate names the convention beside each new element)*

## 4a. Shared-Surface Inventory — grep before you draw, and before you build [STRICT]

`<tokens>` is the token package's folder: its source where the libraries live, or the installed package
(`node_modules/<scope>/tokens-scss`) in an app that consumes it.

Every new surface reuses the app's existing primitives. **Run the inventory and record its output** at
the Mockup Gate (`plan/SKILL.md` step 3), and again before building a surface whose mockup
predates this rule. Every row is a defect that reached a preview past every gate.

| Element on your surface | Run | Use what it shows |
|---|---|---|
| A page's main action — a commit (Save / Continue / Confirm), a decision (Approve / Reject), a jump taken on nearly every visit (a dated list's *Today / Next*) | `grep -rn "app-action-bar" src/app --include=*.html` | `<app-action-bar>`, not a button in the page body: secondary left, primary right, buttons on the content column. A list's pages move with `buildPagerActionBar`: its count stands between the two buttons, while a sentence stays a note above them. A bare `type="submit"` is only for a sub-action — save one card, add a row. Other navigation stays in the page. |
| A page title and subtitle | `grep -rn "page-header" src/app --include=*.html` | `<header class="page-header">` > `.section-title` + `.intro-text`. Never a hand-rolled heading: the global `h1` is hero-sized (`stack-css.md` *Hero tokens*). |
| Any button | `grep -n "&--" <tokens>/base/_buttons.scss` | BEM variants — `.btn.btn--primary`, `.btn--confirm`, `.btn--cancel`, `.btn--danger`. `.btn-primary` (one dash) matches nothing and renders a grey box. |
| A form row's column widths | `grep -rho "form-col-[a-z0-9-]*" src/app --include=*.html \| sort \| uniq -c` | Rows are filled `6+6` pairs or `12 → md-4/md-6`. No row leaves an unfilled half on mobile — a lone `col-6` reads as an accident, whatever §14 permits. |
| A hint under a control | `grep -rn "form-hint" <tokens>/base/_forms.scss` | `.form-hint` as a child of the field it describes, with `aria-describedby` on the `<input>`, not the wrapper. |
| An empty state, badge, dropdown or overlay | §4 and §11 below | The existing primitive. |
| Photos an owner adds, removes, reorders or replaces | `grep -rn "app-media-strip" src/app --include=*.html` | `<app-media-strip>`, never a new list of thumbnails with its own upload button (§4 *Photos edited in place are one list of rows*). Photos that are a record to look at rather than page content are `<app-photo-carousel>`: a tap opens one full screen (`<app-lightbox>`), ✎ edits them in the same strip. A cap on how many is the strip's `max`. |

**Two silent traps:**

1. **A class that matches nothing looks exactly like one that works** — lint, `ngc` and the unit suite
   stay green. Only a computed-style assertion on a real build catches it: add `getComputedStyle` /
   `getBoundingClientRect` to the smoke walk, not a "does it render" check.
2. **Is the partial global?** `.page-header`, `.section-title` and `.intro-text` come from `_shared-sections`, which is
   not: `stack-css.md` *Encapsulation*.

**Placing a shared component somewhere new, re-check its assumptions there.** `<app-action-bar>` is fixed
at the screen's bottom at every width, above the phone's bottom nav (`bottom: var(--mobile-nav-total)`),
and publishes its height as `--action-bar-clearance` for the page's end to keep; while it shows, a phone's
footer gives way to it, and a desktop footer lifts it by its visible height (`--action-bar-lift`), so the bar
rests on the footer rather than below it. A route that hides the bottom nav changes where it stands. Measure it where you put it.

**`<app-action-bar>` shows only while one of its actions can run** (`hasExecutableAction`). Gate every button on what is staged; a navigate-only Cancel is disabled at
rest, and the page's breadcrumb is its exit. **A bar of jumps sets `alwaysShown`** (*Today / Next*):
its greyed button says "you are here" and its note says why the other goes nowhere, so it never vanishes.
Never reserve room for the bar in a page: it publishes its height to `<main>` itself.

## 4. Shared components

### Icons

- **Never a text character as an icon** (`x`, `<`, `>`, `+`).
- **Icons are FontAwesome, rendered with `<fa-icon>`** — never `<i class="fa-solid …">`; the component
  tree-shakes and type-checks.

### Primitives [STRICT]

- **A visual block used in 3 templates becomes a shared primitive before the 4th.**
- **Empty states use `EmptyStateComponent`** (`[icon]`, `[message]`) — never a fresh
  `<div class="empty-state">`.
- **A status is the token package's `.status-badge` with one of five tones** (`badge--neutral · info · success ·
  warning · danger`, `base/_status-badge.scss`, loaded globally): the app maps each of its statuses to a tone, and
  never redefines the badge in a component stylesheet.

### A card's actions: one row, no ground [STRICT]

- **Every action on a card sits in its one `.card-action-bar` row** — delete first, then state (a toggle), settings,
  edit, the drag handle last at the edge (the token package's `_card-action-bar.scss`). No second button block below the card's
  content: *Modifica* on an order card in a list is the row's ✎. An action that reaches the whole page
  — editing every detail of the order a detail page shows — is that page's call to action, below the
  last card, not an icon on one of them.
- **A block edited in its panel ends with 🗑, then ↺, then «Fatto»** (the UI library's `app-edit-panel-end`
  in `app-edit-panel`'s foot): 🗑 first, so it never moves; ↺ appears only while the block differs from
  what is saved (`sameEdit`, `shared/utils/inline-edit.utils.ts`) and puts that block alone back where it
  stands. A card row outside a panel keeps ↺ immediately left of 🗑 (`OWNER_REVERT`).
- **No resting background on the row or its controls** — a hairline above the row separates it; the
  hover wash is the only fill. A glyph with no circle is the whole affordance, so it takes a text
  token (`--primary-text`, AA), never `--primary` (under 3:1).

### A delete stands clear of everything [STRICT]

- **16 px at least between a delete and any other control or field**, at every width: a slip beside it must land on
  nothing.
- **No button with words shares a delete's line.** An action on the whole group (*Add*, *Copy to every day*) goes on the
  line below the group's rows, never at the end of one of them.
- **Where it stands:** first in a card's row and in an edit panel's foot, so it never moves when another action appears;
  after its fields in a list of fields.
- Check: the browser walk opens every page and panel that holds a delete, on a phone and a desktop, and measures it.

### A blocked action says why [STRICT]

- **A button that is off because something is missing or wrong says what, in words, where the button is**, and the field at
  fault says it too, in red under itself. The action bar takes the reason's text key (`blockedKey`); it has no way to turn
  Save off without one.
- **Off with no words is only for nothing to act on**: nothing changed, an empty selection.
- **The reason names the missing thing** (*choose at least one language*), never *check the form*, unless several fields
  are marked at once.
- Check: the compiler, for a Save; `verify` breaks each form once and reads the bar.

### A row of action buttons has one layout [STRICT]

One button alone is centred; two stand at the row's two edges, secondary left and primary right — the action bar,
a dialog, a card's footer alike. **A page's calls to action** stand centred together in the token package's `.cta-row`,
**its secondary actions** (resend, disable: never its main one) in `.page-actions`.

**Every button is as wide as its words, at every width**, a very short word at least two touch targets. Only a phone's
bottom bar and a dialog's foot stretch theirs.
Two too long for one line of a phone stand one under the other, both as wide as the longer: `.is-stacked` on the row.
Check: `check-design-system-use.sh` refuses a stretched `.btn` in an app's styles; the browser walk measures every button.

### On or off is a toggle; adding to a list is the action bar's [STRICT]

- **An on/off choice is `<app-toggle-field>`, never a checkbox**: its name and a one-line description at the left, the
  switch at the right. In a form it changes nothing until Save. A row that shows more than a name and a line ends with
  `<app-toggle-switch>` alone. Check: `check-design-system-use.sh` refuses a checkbox in an app's templates.
- **The search row holds search and filters only.** A list's main action (*Invite a person*) is the action bar's one
  button; it opens the form as a page, not a panel: two surfaces fixed at the bottom cover each other.

### Every wait shows itself, and one press starts one action

- **The button pressed** turns a ring until the answer comes: `busy` in the action bar, `aria-busy="true"` on a `.btn`.
  The page's other actions are off meanwhile, and the handler ignores a second press, keyboard included.
- **The form being sent** is `[inert]`, so what is shown is what was sent; a refusal hands it back with the focus on the
  wrong field.
- **Anything loading** (a page, data) shows in the one `app-loading-bar` under the header.
- **The app starting** shows `.app-starting`, never a blank page.

*(unenforced — `verify` §3: slow the answers down and press three times; one request leaves)*

### Managing people has one shape

Every app builds these pages from the shared parts; its roles, data and server calls stay its own.

- **`/admin`**: one `.link-card` per thing to manage. **`/admin/users`**: search, a read-only `.data-table--stack` (name
  over email, roles, a status badge, a pencil), *Invite* in the action bar.
- **A person's page**: the state, one toggle per role, then resend and disable as `.page-actions`; Save and Cancel appear
  once a role differs. Disabling asks first and can be undone.
- **States**: not sent (warning), invited (info), active (success), disabled (neutral).
- **Nobody locks themselves out**: one's own owner role is locked with its reason, one's own access has no disable, and
  the server refuses to lose the last owner.

### Mutually exclusive elements share one slot

Two elements that are never on screen together take the same place: a state **replaces** the element
it excludes, it never adds a row beside a disabled or hidden one. Fewer elements, no layout shift
between states, and the answer sits where the user looks to act.

- **The canonical case:** a refused catalog card shows ⛔ *Al completo* where *Aggiungi* was — not a
  reason chip under the details plus a disabled button (`catalog-card.component.html`).
- **A disabled control is the tell.** Before shipping one, ask whether its reason could stand in its
  place instead. Keep it disabled only when the user needs to see the action exists and what unlocks it
  (*Salva* on a form with an error).
- **Check at the Mockup Gate:** for each state in the matrix, name the element it replaces; a state that
  only adds is a finding.

### Photos edited in place are one list of rows [STRICT]

- **A collection of photos edited in place is `<app-media-strip>`**
  (UI library): one short row per photo — a 64 px thumbnail that a tap
  replaces, its number, its controls, the drag handle at the right edge — and an add bar last that picks
  a file. It never scrolls sideways, so adding is always one tap at the bottom.
- **The list reports and the host decides.** It emits `reordered`, `removed`, `replaced`, `added` and
  `coverRequested`, and owns no photos. Home confirms a removal, the item editor does not; each host's
  draft rules stay in its own controller.
- **One photo or video on its own** (an About block) is `<app-inline-image-edit>` over
  `<app-media-upload frame="natural">`: the media itself is the control, its replace pill at its foot, and
  `<app-owner-actions>` under it carries the trash. Its host's `accept` says what it takes: photos, videos or both.
  A UI-library component edits its media with these or with `<app-media-strip>` (the hero's list), never with a
  control of its own.

### An editor never loses what was typed, and an upload is named by an id [STRICT]

- **A page editor (one JSON document) extends `CmsInlineEditController`**: it gets the browser-kept draft, the
  restore offer and the merge of a refused save. Never re-implement them per page.
- **An upload is named by a new id** — `MediaUploadComponent` does it unless its host fixes a name (the logo) —
  **into a folder named by the owning record's id**, never by a position, a title or a typed identifier.

### A shared control takes a value in, not only out

**Ask of any shared control: could a host restore it to a previous state?** A control that only emits
(`dateChange` out, nothing in) works until the first consumer needs to reopen saved data — then the
value is correct in the model and invisible on screen.

### The shared design system: styles first, components with few inputs [STRICT]
A look every app renders alike (a table, a card, a badge, spacing, the language flags) lives in the design system, not
in the app: as a **partial applied with a class** when the content varies by app (a table's columns, cells, sorting
and paging stay in the app's markup), as a **component** only when markup and behaviour are identical and its inputs
are few. A component that takes every column, template and sort rule as configuration is not shared, it is moved. The
app installs the packages by their real names at one exact version and copies nothing they ship; a gap is fixed in the
design system first. The principles and the per-app status: the `adopt-design-system` skill, §0 and §5a.
Check: `scripts/ci/generic/check-design-system-use.sh`.

### Share the renderer when the fields match; share the component only when the lifecycle does

Two surfaces that render the same fields are not therefore one component. **Same fields ⇒ share the
renderer. Same lifecycle and same audience ⇒ share the component.** The order confirmation (a cart
draft, anonymous-capable) and the order detail (a persisted order, behind guards) share the line
renderer, `<app-order-lines>` (`features/reservation/booking.component.html:25`,
`features/account/order-detail/order-detail.component.html:102`), and stay two components.

- **A shared renderer takes capabilities, never a variant:** `canEditQuantity`, `canRemove`
  (`shared/components/order-lines/order-lines.component.ts:44`, `:46`) — not `variant: 'cart' | 'detail'`.
  Branching on *who renders it* moves the divergence inside one file, where it is harder to see.

### Filter, search and view bar — one shared component [STRICT]

- **Every list surface with filters, sort, search or a view toggle uses `FilterBarComponent`**, driven
  by a config object. No bespoke filter row.
- **Data controls and presentation stay separate:** filter facets and sort are config facets and
  search is optional; the **view is never a facet**, and nothing branches on `key === 'view'` (`AGENTS.md §2`
  *Data-Driven State*). A list with a count puts its toggle in `<app-results-bar>`; one split by tabs puts a
  switch at the end of the row under them (`/history`), and tab and view never change each other.
- **A segmented toggle shows its icon and its word at every width** (`<app-view-toggle>`):
  *Approva | Rifiuta*. No icon-only or
  selected-word-only variant — the choice must not depend on which segment is selected. A single button that
  switches to the one other view may show its icon alone on a phone, named for a screen reader.
- **The bar is presentational.** It emits `facetChange` and `searchQuery`; the host owns state and URL
  sync.
- **A row of controls stays one row** (`white-space: nowrap`): when it does not fit at 360 px the content gets
  shorter — *1 richiesta*, not *1 richiesta a settembre* when the period is already on screen — never a second
  line or an ellipsis. Checked by the smoke walk at 360 px on `/history`.

### Dropdowns and overlays close on an outside click, one open at a time [STRICT]

A floating panel closes on a `document:click` whose target is outside its host, and **its trigger click
never calls `stopPropagation()`** — that propagation is what lets a sibling's listener close the sibling.

```typescript
// ❌ opening dropdown B leaves A open
toggle(event: Event) { event.stopPropagation(); this.isOpen.update(v => !v); }

// ✅
toggle() { this.isOpen.update(v => !v); }
@HostListener('document:click', ['$event'])
onDocumentClick(event: Event) { if (!this.eRef.nativeElement.contains(event.target)) this.close(); }
```

Reference: `CustomDropdownComponent` (UI library): its `document:click` listener and its trigger. Stopping propagation on an **option** click or a handled key is fine — only
the trigger must propagate.

### A panel's open class is not its active-descendant class [STRICT]

Bind the panel's visibility and the trigger's "a route inside me is active" highlight to **two
different classes**. One class for both pins the panel open whenever the route matches.

```html
<!-- ❌ with `&.open .panel { display: block }` -->
<li [class.open]="isActiveDescendant() || isManuallyOpened()">

<!-- ✅ -->
<li [class.open]="isManuallyOpened()" [class.is-active]="isActiveDescendant() || isManuallyOpened()">
```

- Reference: the header's "More" item (`layout/header/header.html:33`), fed by
  `CatalogMenuStateService.isGroupActive` (`core/services/catalog/catalog-menu-state.service.ts:130`).
- **Verify with `getComputedStyle` on the panel in a live browser.** Unit tests with a mocked DOM passed
  each time this shipped.
- **Grep on touch:** before writing a `[class.open]` on a collapsed trigger, grep this file for
  "active-descendant".

### A full-viewport overlay is a root-level sibling [STRICT]

`<app-bottom-sheet>`, or any `position: fixed` overlay, sits at the template root — **never inside an
ancestor that is a stacking context** (`sticky` or `fixed` with a `z-index`). Inside one, its own
`z-index` competes only within that context and loses to page-level fixed elements, which can then
block the sheet's touch and scroll.

```html
<!-- ❌ -->
<div class="sticky-bar-with-zindex"> … <app-bottom-sheet>…</app-bottom-sheet> </div>

<!-- ✅ -->
<div class="sticky-bar-with-zindex">…</div>
<app-bottom-sheet>…</app-bottom-sheet>
```

It shipped twice, in two unrelated components, before it became a rule.

### A panel that blocks the page darkens it; one that leaves it usable leaves it clear [STRICT]

Every sheet, dialog or menu the reader must close first lays the same ground over the page, `var(--scrim)`: never an
amount of its own, never a blur. A panel beside which the page still works (an edit panel, a dropdown) lays nothing. Only a
photo or a video opened full screen stands on its own near-black. **Check:** the design system's `npm run measure` reads the
page behind each of its panels; a panel an app draws itself is kept by review.

### A page a reader never gets lost in [STRICT]

- **Every tenant's public Home ends with `<app-share-link>`** (the UI library's `share-link`), sharing the tenant's
  public address from `resolvePublicUrl` (the platform library), so a visitor can pass the site on in one tap.
- **A page with two or more titled sections renders `<app-section-jumps>` under its header**, one jump per section,
  and each section is an anchor that clears the header and the jumps' sticky row. Dashboards included. The jumps are
  one bar that slides in under the header once the page's header scrolls away, or when it takes keyboard focus; they
  take no room on the page, so it puts no margin around them.
- **A page read by scrolling alternates its sections' grounds** (the token package's `.sections-alternate`, every
  section `.content-section`, titled or not): the first under the page's title on the theme's tint, the next on the
  page's, edge to edge, with the theme's room around each (`--band-pad-y`). A story sets a paragraph beside its photo on
  a desktop (`.paragraphs--side-by-side`). Home, About, Contact, Privacy and a join page do; a list with its filters, a
  form and a dashboard stay on one ground. A page never paints a section's ground by hand.
- **A section of a page read by scrolling enters as it scrolls into view** (`appRevealOnScroll`, with
  `[revealOff]="editMode()"` where the page is editable); the app chooses the entrance once (`provideRevealOnScroll`)
  and its timing in the theme. A catalog, a list or a form never animates its content. A seasonal decoration
  (`app-seasonal-theme`) may cross them: it is not their content, takes no tap, and has a button that stops it.
- **A section's title is an `h2` with the shared `.section-subtitle`**, never a page's own label style; sections are
  separated as sections, never boxed into cards. **Not a section:** a hub's destination cards, a list's items, a
  catalog's groups and a record's fact cards (an order's details) keep their own titles and need no jumps.
- **A link that takes the reader somewhere is a button**
  (`btn btn--outline`), at least a touch target tall; a name inside content stays a text link.
- **Editing is entered from the header's ✎** (the platform's `EditModeService` + `EditableSurfaceService`, the UI
  library's `shell-edit-toggle`) on a route that declares `editableSurface`; Save and Cancel are the action bar's.
- **No page scrolls sideways at 360 px, even with system text doubled.** Rows shrink and wrap rather than widen the
  page; `html, body { overflow-x: clip }` is the last safety net, never the fix — `clip`, never `hidden`, which
  makes `body` a scroll container and unsticks every `position: sticky` inside it.

*(unenforced — `verify` §3, walked at 360 px in mobile emulation with normal and doubled system text)*

## 11. Select / Dropdown / Native-Control Avoidance [STRICT]

- **No native control whose picker the OS draws** — `<select>`, `<input type="color">`, `type="date"`,
  `type="time"`, `type="datetime-local"` — unless the Tech Lead asked for that exact control on that
  exact field. Build a themed component instead: a trigger button, a `position: fixed; inset: 0`
  invisible backdrop that closes on click, and a `position: absolute` panel under the trigger — as
  `IconPickerComponent` and `ColorFieldComponent` do.
  **Exempt:** `type="file"` (a filesystem boundary), permission prompts, and checkbox/radio (themed with
  `accent-color`).
- **`CustomDropdownComponent` is the dropdown**, never `<select>`. It implements
  `ControlValueAccessor`, so a form binds it with `formControlName`; outside a form use `[value]` +
  `(selectionChange)`. Its styling already matches `.form-input` — no second dropdown style.
- **Never show a raw value as a label.** Every option and user-facing enum shows a translated label; the
  value is for the control and for persistence only.
- **Options are `DropdownOption[]`** (`{ value, label, icon?, description? }`) **with `label` already
  translated** — the component renders it without a pipe. A mapping example: `toDropdownOptions()` in
  `features/admin/components/catalog-manager/catalog-form-options.controller.ts`.

## 14. Compact Forms — 12-Column Grid [STRICT]

- **`.form-row` is a 12-column CSS grid** (`<tokens>/base/_forms.scss`). Two or more fields on one
  conceptual row share a `.form-row`, and every direct `.form-field` child sets its width with
  `.form-col-{n}` — never equal flex distribution, never an unset width.
- **`n` is `2`, `3`, `4`, `6` or `12`; nothing else exists.** `_forms.scss:122` generates only those, so
  `form-col-8` compiles, lints and renders with no error while matching nothing. Check a field's real
  width with `getComputedStyle(el).gridColumn`. Size a field to its content: a row's columns need not
  sum to 12, and leftover space is never redistributed.
- **Mobile-first.** `.form-col-{n}` applies at every width; `.form-col-md-{n}` overrides it from 769 px
  (`_forms.scss:129`; mobile is ≤ 768 px). Short fields pair `6+6` on mobile; `12` is for content that
  needs the whole line — a textarea, the odd one out of three.
- **A field group that an input reveals stays in that input's `.form-row`**, so it appears beside the
  input on desktop; the grid re-flows when an `@if`-gated item appears.

```html
<!-- ✅ features/admin/components/catalog-manager/catalog-builder-form.component.html:81 -->
<div class="form-row">
  <div class="form-field form-col-12 form-col-md-4"> … limit-bookings toggle … </div>
  @if (form.controls['limitBookings'].value) {
    <div class="form-field form-col-6 form-col-md-4"> … max per day … </div>
    <div class="form-field form-col-6 form-col-md-4"> … max per hour … </div>
  }
</div>
```
