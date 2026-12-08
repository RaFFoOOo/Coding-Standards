---
paths:
  - "**/src/app/core/services/nav/**"
  - "**/src/app/layout/**"
  - "**/src/app/*.routes.ts"
  - "**/navigation.json"
  - "**/SeedNavigation.cs"
  - "**/lib/breadcrumb/**"
  - "scripts/ci/*/check-nav-*.sh"
---

# Navigation — reachability and placement

These are `stack-angular.md` §13 and §13a; the headings keep the numbers, so those citations land here.
Paths are relative to `{webapp}/src/app/`. §13 answers *is it reachable?*; §13a answers *from where?*

## 13. Routing & Navigation Discoverability [STRICT]

- **No orphan routes.** A route meant for repeat access is reachable from **persistent chrome** — the
  header icon cluster, the nav row (`NavigationConfig` `primary` / `secondary`) or the account menu.
  An inline link inside another page's content is additive, never the only way in. Exempt: redirect
  targets (`not-found`, `access-denied`, `wip`) and steps inside an already-guarded flow.
- **The entry point must be visible to the route's audience.**
  - A page for **every visitor, anonymous included**, needs a header icon or a nav-row item. The
    account menu does not count: an anonymous visitor sees it empty, or is sent to log in.
  - A page for **one role that already has a hub** may sit one hop from it — `admin/users` and
    `admin/booking-availability` behind `/admin` (`admin.routes.ts:50`, `:39`). That never licenses
    burying a public page the same way (reached only by an inline link and a dashboard card).
- **A detail page that no nav entry reaches renders `<app-breadcrumb>` as its first element**, before
  the page header: the host gives the whole trail (`routerLink`, translated label), the current page
  last, and the component shows the way back to the nearest page above it, «‹ parent»; the page's own
  `h1` names it, once, in the page-title style every page's first title has. Build the trail as a
  `computed()` `BreadcrumbItem[]` whenever a label resolves later (the entity's own name). The browser's
  back button is not a substitute. Reference: `history/:orderId` —
  `features/account/order-detail/order-detail.component.html:7` and `.ts:123`.

- **An address is English, whatever the interface language, and each path is written once.** A path, a
  route parameter, a query key and a fragment id are part of the address a person bookmarks, shares and
  reads aloud to support, and outlive any one translation: `/samples/:code#analyses`, never
  `/campioni/:codice#analisi`. Every path the app links to is one constant in `core/app-paths.ts`, read by
  the routes, the guards, the menus and the sign-in's return address (also registered with the identity
  provider): a rename is one line plus that registration.

## 13a. Navigation Placement Doctrine [STRICT]

Placement was reversed in **four consecutive sprints (31, 37, 42, 43)** — an admin gear added then
removed, edit mode made an action then a toggle again. Every rule below is checkable, so it cannot be
re-argued; where the type table and an invariant disagree, **the invariant wins**. Reopening one
takes a recorded decision, as the split by type did.

### The invariants

1. **One model, renderers split it by type.** Persistent navigation is one ordered, typed list,
   `NavModelService.items`. Each renderer shows the types it hosts, in model order: the phone's tab bar
   `act` + `mine`, cut to its capacity; the header's row on a desktop `home` + `learn`, then `act` + `mine`
   to the same capacity, each an icon over its short label (icons alone below 1024 px); the menu (☰, at
   every width) every item, pages then actions. A renderer never builds, reorders or relabels items, and
   selects on nothing but `type`; a short label is the item's own (`shortLabelKey`), never the renderer's.
   *Check:* `git grep -n "items" -- {webapp}/src/app/layout` shows renderers bound to the model's
   items or a by-type selection of them, never a list of their own.
2. **The bar is role-invariant.** Every visitor sees the same bar. Anything only one role can use is
   not a nav item: it goes in the menu's account rows.
   *Check:* the nav model has no role dependency at all — not a branch that happens to agree today.
   `grep -c IUserProfileService {webapp}/src/app/core/services/nav/nav-model.service.ts` → 0.
3. **Conditional presence is a dead-link guard, never a preference.** An item is omitted only when its
   destination does not exist for this tenant or user — an unconfigured catalog group, order history
   for a guest. Never omitted, reordered or promoted because it was judged more or less useful.
   *Check:* every omission traces to a missing destination, not to a role or a frequency claim.
4. **A new item never displaces an existing one.** It joins its type's home; if the bar is full,
   the `act` + `mine` overflow is in the menu only, and nothing else moves. Removing an item
   shortens its row without redistributing the slot.
5. **A label never changes meaning** with data shape, count or role — label by what the item does.
   *Check:* no label expression branches on a count, a role or an `isSingleton`-style flag. (A
   one-catalog group was once labelled with the catalog's name and a multi-catalog group with its
   action, so the label flipped noun → verb when a second catalog was added.)
6. **A `#fragment` is never a nav destination.** It looks like a route and behaves like a scroll. Make
   the section prominent on its own page instead; in-page anchors inside content are fine.
7. **The pages' order is authored.** The menu follows the tenant's `navigation.json`: `primary` first,
   then `secondary`. Pages and actions never compete for a slot.
   *Check:* no route or label literal in the nav model decides an item's rank.

**The menu groups by type, without headings.** The pages, a divider, the actions, in model order, then a
fixed session tail: languages as flags, the account or Accedi, Info, Esci. If it ever needs headings, it
holds something that is neither a page nor an action.

### Type → home

| Type | What it is | Home |
|---|---|---|
| **Home** | The site's start page | The logo, first in the header's row and in the menu — never a tab |
| **Act** | What a person comes to do: a catalog (book, order, explore), the contact form | The bar, the header's row after the pages, the menu |
| **Mine** | This user's own state: the dashboard (first), History (after *Act*) | The bar, once the state can exist (invariant 3) |
| **Manage** | Role-exclusive administration (Admin) | The account rows — invariant 2 forbids the bar |
| **Shortcut** | A faster path to a destination the bar already reaches | Corner cluster, only while it beats the bar. None today: checkout is the catalog page's action bar, and the bar's catalog item carries the selected count |
| **Learn** | Brochure and trust content (About, Friends, Join us) | The header's row and the menu, in authored order (invariant 7) |
| **Mode** | Changes how the current page behaves (edit mode) | Corner cluster, only on surfaces where it applies — not a destination |
| **Session / Preference** | Language, account or login, Info, logout | The menu's fixed tail |

**Placement follows measured frequency per audience.** A returning person goes to what they do, a
first-time visitor lands on Home: so actions get the phone's bar. A desktop has room for both, so its
header shows the pages too, as a business site's header is expected to. "Owners use Order daily" is
an argument only with the page views that show it (App Insights, per route and per signed-in state).
