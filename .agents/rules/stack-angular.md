---
paths:
  - "**/*.ts"
  - "**/*.html"
---

# Angular / TypeScript

The language-agnostic rules — decoupling, strict typing, exceptions, async — are `AGENTS.md` §2–§3,
which loads every session. This file holds their Angular form and what only Angular needs. Paths are
relative to `{webapp}/src/app/`.

> **Moved — numbers kept, so existing citations still resolve:**
> - §4 *Styling* → `stack-css.md` · §4 *Text Content* and §9 → `stack-i18n.md` · §4 icons and shared
>   components, §4a, §11, §14 → `stack-shared-ui.md`
> - §12 → `stack-angular-testing.md` · §13, §13a → `stack-navigation.md`

## 1. TypeScript Strictness

The Angular form of `AGENTS.md §2` *Strict typing*.

- **`"strict": true`** (`{webapp}/tsconfig.json:6`). **[ARCHITECT REQUIRED] No `any`** — narrow an
  `unknown`, or write a generic.
- **Explicit interfaces** for every `input()`, API response and domain model.
- **[STRICT] Every class property carries an explicit type**, signals in their full generic form
  (`Signal<T>`, `InputSignal<T>`, `WritableSignal<T>`, `ModelSignal<T>`):
  - ❌ `readonly isReady = computed(() => true)`
  - ✅ `readonly isReady: Signal<boolean> = computed(() => true)`

  ESLint enforces the constructor case:
  `@typescript-eslint/consistent-generic-constructors: type-annotation` (`{webapp}/eslint.config.js:47`).

## 2. Component Architecture

- **Presentational components take `input()` / `model()` and emit `output()`**, with no API service;
  containers fetch and pass data down (`AGENTS.md §2` *Keep the boundary thin*).
- **A complex component — a table, a form — takes a config object** (`TableColumnDefinition[]`), not
  hardcoded markup.
- **`ChangeDetectionStrategy.OnPush` on every component.**
- **Independent data sources load in parallel with `forkJoin`** — never a chain of subscriptions.
- **`formArrayName` sits on the parent of `[formGroupName]="index"` children.** Without it the controls
  do not resolve: `Cannot find control with path: 'N -> fieldName'`.
- **Client validators are UX, not security** (`AGENTS.md §3` *Dual-Side Validation*): mirror every server
  constraint in the form, and never ship a constraint that exists only on the client.
- **Animate with CSS transitions, not JavaScript**, and avoid layout thrashing.
- **A value that is constant for the tenant is read where it is used — by a pipe or a service — never
  passed down as an input.** `MoneyPipe` reads `TenantConfig.currencySymbol` itself. As an input, the
  symbol runs through every component between the source and the view, and removing it touches each
  one. The multi-language editors read the tenant's languages through `injectTenantLanguages()` for the
  same reason.

### A component is created only if it is rendered [STRICT]

A component shown at one breakpoint, or in one state, is gated by `@if` — never hidden with
`display: none`. CSS hides paint, not work: the component is still built and still runs its
subscriptions and HTTP requests.

```html
<!-- ❌ both exist at every width; the hidden one still fetches -->
<app-footer></app-footer>          <!-- footer.scss: @media (max-width: 768px) { display: none } -->
<app-mobile-nav></app-mobile-nav>  <!-- mobile-nav.scss: :host { display: none } on desktop -->

<!-- ✅ exactly one exists — app.html:25 -->
@if (isDesktop()) { <app-footer /> } @else { <app-mobile-nav /> }
```

A CSS-hidden component still builds its DOM and fires its own requests; `@if` builds nothing.

- **The breakpoint comes from `ViewportService`** (the platform library), which is
  `matchMedia`-backed — never a `resize` listener, never `window.innerWidth` in a component.
- **Media queries stay correct for layout**, and for hiding an inner element of a component that
  renders anyway. The test: if what you are hiding has its own selector in a template, it is an `@if`.
- **jsdom has no `matchMedia`**, and a missing stub fails a whole spec file.
  `{webapp}/src/test-setup.testing.ts` stubs it with `matches: false` (desktop), because every media
  query here is a `max-width` query.

## 2a. Modern Angular Standards [STRICT]

- **`inject()`, never constructor injection**, for services and tokens. A plain class built with
  `new` is not DI (the UI library's `CustomDropdownKeyboardController`).
- **Inject the interface token, never the Mock or Http class** — `inject(IOrderService)`. Each token is
  bound per service by `provideByMode` (`app.providers.ts:43`): the Angular form of `AGENTS.md §2`
  *Depend on abstractions*.
- **A Mock class bound through a token does not declare `@Injectable({ providedIn: 'root' })`**, so
  injecting the class directly fails at resolution instead of silently creating a second instance.
  Check with `git grep -nE "^@Injectable" -- '{webapp}/src/app/**/mock-*.ts'`;
  grep the decorator, not the text — each file's "Does NOT declare" comment matches a bare search.
- **Injected services are `private`, and templates never reach them.** Expose a named `readonly`
  property instead:
  - ❌ `[value]="myService.someSignal()"`
  - ✅ `readonly someValue = this.myService.someSignal;` → `[value]="someValue()"`
- **`viewChild()` references are `private`;** a template never reaches a child's internals
  (`childForm.form.invalid`). Expose proxy signals (`computed(() => child()?.value())`) and proxy
  methods instead. Prefer signal `viewChild()` to `@ViewChild()`.
- **To bridge a child form's state into a signal,** bump a version signal from
  `form.statusChanges.pipe(takeUntilDestroyed())` and read it inside
  `computed(() => { version(); return this.form.invalid; })`.
  - **[STRICT] `dirty`/`pristine` and `touched`/`untouched` emit nothing.** `markAsPristine()`,
    `markAsDirty()`, `markAsUntouched()` and `reset()` change the flag silently, so bump the version in
    the same method that calls them — as `CatalogDirtyTrackingController.markSaved()` does.
  - **[STRICT] So does every `{ emitEvent: false }` write** — `patchValue`, `setValue`, `enable`,
    `disable`, `updateValueAndValidity`. Each one that can move validity bumps the version where it
    happens, including inside an `effect()` fed by data that arrives after construction. The all-Mock
    build resolves most such data synchronously, before the `computed` first reads, so **no Mock test
    or walk sees the stale value** — only the real backend shows a valid form locked.
- **Control flow is `@if` / `@for` / `@switch`**, never `*ngIf` / `*ngFor`.
- **Separate `.html` and `.scss` files**, unless the template is static text under 3 lines.
  **`standalone: true`** on every component.
- **No logic in a template:** ❌ `(click)="isOpen = false"`, ❌ `(click)="isOpen.set(false)"`;
  ✅ `(click)="closeDropdown()"`.

## 3. Data Service & Mocking Strategy

- **[ARCHITECT REQUIRED] Every API service has a Mock, and every change starts from it** (`BookingService` →
  `MockBookingService`): the frontend always runs and is tested with no backend in place.
  A new or changed API is drawn first in its Mock and the page built on it; the Http class follows the server.
- **Each service switches on its own `ServiceMode`** (`'Mock' | 'Http'`, `environments/service-mode.ts:2`)
  under `services` in the deployment's runtime configuration, wired by `provideByMode` — never one global
  `useMocks` flag.
- **Mocks return synthetic data with a realistic `delay()`.**
- **No secret in a committed mock payload.** A mock that needs one merges it in from
  the deployment's configuration after loading — the platform library's `MockTenantConfigService`
  (`mockStorageSasTokens`, read through `PLATFORM_ENVIRONMENT`).
- **[STRICT] Before proposing a persisted value, check whether CSS can derive it** from tokens that
  already ship (`color-mix()`, `calc()`) — no seed, no migration, no backend deploy (`AGENTS.md §1`).
- **[STRICT] A data adapter fetches; a service owns state** (`AGENTS.md §2` *Separate fetching data
  from owning state*). An `IFoo` / `MockFoo` fetches, maps and registers data — no `signal()`,
  `computed()`, `localStorage` or business logic. State, preferences and shared behaviour live in a
  `providedIn: 'root'` `FooService` that consumes the adapter.
  - ✅ `MockLanguageService` loads files; `TranslationService` owns the signals, activation and persistence.
  - **Check before committing a new adapter:** grep it for `signal(`, `WritableSignal`, `computed(` and
    `localStorage`.
- **[STRICT] Two halves of one user action share a lifetime.** When state accompanies something already
  persisted, ask what happens if only the other half survives a reload. `CartService` persisted the
  items while `EditOrderModeService` kept *"this is an edit"* in memory, so after a reload confirming
  created a second order. Test it with a **second `TestBed` seeded from what the first
  stored** — a mocked `setItem`/`getItem` pair with no store between them cannot fail this way.
- **[STRICT] Interface parameters identify a resource by its stable id** (`AGENTS.md §2`):
  `getAll(tenantId: string)`, never `getAll(tenantName: string)`. A mock that needs a name for a file
  path resolves it internally.
- **[STRICT] A server-state interface returns `Observable`, never `Signal`.** A mock simulates the
  backend with a plain array and `of(…).pipe(delay())`, so the Http adapter is a drop-in swap. The
  `Signal` cache lives in a `FooStateService` (`providedIn: 'root'`).
  - ✅ `IOrderService.getAll(): Observable<OrderRequest[]>` (`core/services/order/order-service.interface.ts:17`),
    cached by `OrderStateService`.
  - **Exception — client-side session state may be a `Signal`:** `IAuthService.isAuthenticated`
    (the platform library's `IAuthService`). The test is ownership: server-owned →
    `Observable`, client-projected → `Signal`.
- **[STRICT] A page loads only what it shows, and loads it progressively.** Each request fetches data the
  page draws now: never what appears only after a further click (a dialog's details, the next page of a
  list, a tab not open), and never a whole collection to compute one number (ask the API for the number).
  Heavy parts arrive on their own, when they reach the screen: the page shows its header first, and each
  chart asks for its values as it scrolls into view, holding its exact place while it waits. A shared value
  (a count in the navigation) is asked once and refreshed by the event that changes it, never on each page
  change. When that event happens on somebody else's screen, the value is asked again when the page it is
  about opens, and on no other page.
  - ❌ A badge that fetches a whole queue at every navigation to count it.
  - **Check:** `verify` §3 lists each changed page's API requests, on opening and after scrolling, in the PR
    body; each must be drawn on that screen. The causes to look for are §3b.
- **[STRICT] Start early, wait late.** Two requests that do not need each other's answer start together; only the
  use of a result waits. A step that starts when another ends, without needing it, is a waterfall: each costs a
  phone 0.2–0.4 s. Whoever asks second joins the request already running (one kept promise), never sends another.
  - ✅ The opened page's code and the texts start beside the site's settings (the platform library's
    `startOpenedPage`); a file every page needs under a fixed name is a `<link rel="preload">` in `index.html`.
  - **Check:** the browser's network log on a slowed connection; for each request that starts late, name the answer it needs.
    Take times some minutes after a deploy: right after it the hosting serves new files slowly, and a real gain does not show.
- **[STRICT] A value the deploy writes lives in the first file only** (`main-*`). Files named after their content are
  kept by the browser for a year, so the same name must always mean the same content.
- **[STRICT] A list that can grow is paged on the server**, with its filters and sort as
  query parameters validated there: the browser receives one page and the total, never the whole collection to
  page, filter or sort itself. A list of a fixed, small vocabulary (the roles) is exempt.
- **[STRICT] A response carries only what its page shows**: no field is sent so the
  browser can filter, sort or compute what the server could. When a filter moves to the server, the fields that
  served it leave the response in the same change.
  - ❌ A list that sends every row's hidden fields so the browser can filter on them.
  - **Check:** the PR body lists each changed response's fields against what the page draws.

## 3a. Runtime Configuration [STRICT]

The Angular form of `AGENTS.md §3` *Config Separation*: one bundle, every deployment's values at startup.

- **The deploy step writes `/config.json`** from the GitHub environment's variables, with `jq` so no
  value needs escaping: addresses (API, sign-in authority, storage), switches, `services` modes.
- **`main.ts` fetches and checks it before `bootstrapApplication`**, then provides it as an
  `APP_CONFIG` token. Every key is required and none has a default in code: a missing or malformed
  file stops the app with a plain message, never starts it against an address written in the source.
- **`environment.ts` keeps only product facts** that are the same everywhere; no `fileReplacements`
  per deployment, no preview build. Locally `ng serve` reads a git-ignored `config/config.json` copied
  from the committed `config.example.json` (keys only, no address).
- **`/config.json` is served `Cache-Control: no-store`** and excluded from the SPA fallback, so a
  missing file is a 404 and a changed variable takes effect on the next load; the smoke gate checks both.
- **A switch that must never be on in production** (error diagnostics) is fixed per deploy job, never
  an editable variable.
- **Crawler-read HTML** (Open Graph tags) cannot wait for the app, so it stays a deploy-time
  replacement in `index.html`, still fed by the deployment's variables.
- **Check:** `scripts/ci/generic/check-no-endpoint-literals.sh {webapp}/src/app {webapp}/src/environments
  {webapp}/src/main.ts {webapp}/config/config.example.json` in the shared build. A public link a person is sent to
  (a chat, a map), the same in every deployment, passes through the project's list of hosts, `--allow-hosts <file>`.

## 3b. Extra requests: the causes met, and the question that finds each [STRICT]

Read it before writing a request, and again in `verify` §3. A new cause is added here in the change that fixes it.

| ☐ | Cause | Ask | Do instead |
|---|---|---|---|
| 1 | **Every page needs it, and it travels alone** (the menu's catalogs) | Does every page ask this right after the first answer? | The first answer carries it; it is read again only after a write that changes it |
| 2 | **One request per row** (each catalog's settings, its full days) | Would one more row mean one more request? | One request for the whole list |
| 3 | **Two parts of a page ask the same thing** (closed periods by the footer and the calendar, a month by two date fields) | Who else on this page reads this address? | One shared read (the platform library's `SessionCacheService`), or wait for the one on its way |
| 4 | **Asked again at each return to a page** (the friends) | Did anything change since the last visit? | Keep the answer for a stated time (`getOrCreate(key, ask, keptForMs)`); the write that changes it drops it (`evictAfter`) |
| 5 | **Asked where nothing uses it** (closed periods on a site with no opening hours) | Does this site, for this person, draw it? | Ask only when the part that shows it is there |
| 6 | **A second request only for a number** (how many were rejected) | Could the list's own answer say it? | The list's answer carries the count |
| 7 | **A save sends what nobody changed** (every catalog on the page) | What did the person touch? | Send only what differs, compared whole: the rest undoes what others saved meanwhile |
| 8 | **A write some part of the site never hears of** (a deleted catalog left in the menu) | Who else shows this? | One notifier announces every write, a delete included, and each listener reads once |

- **Check:** at the sprint gate, each page's requests signed in and out: the project's own count where it has one
  (a browser walk that fails a page above its recorded number, or an address asked twice), else the browser's network
  log. It finds 1–3, 5 and 6; 4, 7 and 8 are kept by review.
- **Fewer requests is not a faster page.** One that runs beside others costs the server and the visitor's data, not the
  wait; the wait is the longest chain of one after the other. Claim a gain in time only from a measurement in time.

## 5. Debugging & Reliability

- **One global `HttpInterceptor` catches HTTP errors** (`AGENTS.md §3` *Exception Safety*) and logs the
  context, input and error together — the platform library's `errorInterceptor`.
- **[STRICT] Code fetched on demand can be missing, and the page says so or recovers.** An update of the site takes the
  previous version's files away, or the connection drops, while a page is open. A route is covered by the router's error
  hook (the platform library's `withPageRecovery()`). Any other `import()` or `@defer` handles its own failure: a tap
  that needs it calls `PageRecoveryService.recover()`, a `@defer` that draws the page's content has an `@error` with
  `<app-page-unopened>`, a decoration may stay away.
  - **Check:** open the page, take its file away (a 404 for that `chunk-*.js`), do the step.
- **[STRICT] An update keeps the files of the version it replaces.** Files named after their content are served for a
  year (`max-age=31536000, immutable`), so the old and the new ones stand side by side: before the upload, and after
  every value is written, `scripts/deploy/keep-live-files.sh <live address> <built folder>` adds the live version's.
  `index.html` is asked for again each time, and a missing file is a 404, never the app's page.
  - **Check:** list the live files before a deploy, ask for each after it.

## 6. Memory Safety & Subscriptions

- **Prefer `toSignal()` or the `async` pipe to `.subscribe()`.**
- **[STRICT] Every `.subscribe()` has a cleanup** — `takeUntilDestroyed()`, `DestroyRef` or the `async` pipe.
- **[STRICT] `take(1)` alone is allowed only in a `providedIn: 'root'` singleton**, which is never
  destroyed (`core/services/order/order-state.service.ts:169`). Anything with a real `DestroyRef` — a
  component, a component-scoped controller — combines both:
  `.pipe(take(1), filter(Boolean), takeUntilDestroyed(this.destroyRef))`. Reference: the confirm-dialog
  subscriptions in `ServicesInlineEditController` and `CatalogGridEditCoordinator`.
- **[STRICT] A route param becomes a signal through `toSignal()` at the field**, never `.subscribe()` +
  `.set()`:
  ```typescript
  // ✅
  readonly catalogType: Signal<string> = toSignal(
    this.route.paramMap.pipe(map(params => params.get('catalogType') ?? '')), { initialValue: '' });

  // ❌
  ngOnInit() { this.route.paramMap.subscribe(params => this.catalogType.set(params.get('catalogType') ?? '')); }
  ```

## 7. Reactive State Management

- **`signal()`** for mutable local state · **`computed()`** for derived state · **`effect()`** only for
  side effects (storage, logging, DOM), never to derive state · **`linkedSignal()`** for state derived
  from inputs that the user can override · **`input()` / `output()` / `model()`** between components.
- **[STRICT] Optimistic updates on a server-owned list:** `toSignal(http$, { initialValue })` →
  `linkedSignal(() => serverSignal())`. `toSignal` owns the subscription; the `linkedSignal` takes
  `.update()` edits, resets itself when the source re-emits (a route or tenant switch, a refetch), and a
  failed PATCH reverts with `.update()`. **Banned:** a constructor `loadX()` + `WritableSignal` + `.set()`
  inside `.subscribe()` — it loses `switchMap` cancellation on a fast tenant switch. Migrate a legacy
  component when you next touch it.
- **[STRICT] No debounce or delay between an input and the state it changes** — the Angular form of
  `AGENTS.md §3` *What a user's input changes depends on what they did*: no `debounceTime` or
  `setTimeout` on that path, and worst of all on a persisted identity (a route slug, a storage key). A
  display-only timer is fine — `ToastService` (platform library) auto-dismisses a toast.
  - **The tell:** a spec needs `vi.useFakeTimers()` to describe production behaviour.
  - **The number:** a synchronous write of a draft costs a fraction of a millisecond; measure it before
    claiming a debounce saves anything.
- **[STRICT] A dependent filter follows its parent.** Its options are a `computed()` of the parent's
  value, and its selection resets to "All" the moment it becomes invalid — never a stale child selection.
  Reference: `setType()` in `features/group-tab-page/group-surface-facet.controller.ts:161` clears
  `selectedCategory` once it is no longer in `availableCategories()`.

## 8. File & Folder Structure

- **Code is organised by business feature** — `features/<feature>/` holds its components, services and
  models — not by technical type.
- **[STRICT] A feature never imports from another feature** (`AGENTS.md §2`). A part two pages show goes to
  `shared/`, a rule or a state two pages need goes to `core/`, and a section only one page shows lives in that
  page's folder. The folders are read when the linter starts, so a new feature is covered without an edit:
  ```js
  // Import boundary between features: each folder of features/ may import from core/ and shared/, never from a sibling.
  const FEATURES = readdirSync(`${__dirname}/src/app/features`, { withFileTypes: true })
    .filter((entry) => entry.isDirectory()).map((entry) => entry.name);
  // …in defineConfig([ ])
  ...FEATURES.map((feature) => ({
    files: [`src/app/features/${feature}/**/*.ts`],
    ignores: ["**/*.spec.ts", "**/*.testing.ts"],
    rules: {
      "no-restricted-imports": ["error", { patterns: [{
        regex: `^(\\.\\./)+(features/)?(${FEATURES.filter((other) => other !== feature).join("|")})(/|$)`,
        message: "A feature may not import from another feature: move what both need to shared/ or core/.",
      }] }],
    },
  })),
  ```
- **File names are kebab-case** (`user-profile.component.ts`).

## 10. Multi-Tenant Architecture [STRICT]

- **Tenant assets resolve at runtime** through `StorageService.getResourceUrl()`
  (platform library) — never a hardcoded `assets/` path to a tenant's
  logo, favicon or image.
- **Browser storage keys are tenant-prefixed** — `{short}_{tenantId}_{key}`, built in
  the platform library's `LocalPersistenceService`.
- **Components adapt their behaviour and wording to the tenant's business type.**
- **[STRICT] A config value that drives behaviour in several components is centralised in one service of
  named signals** — never `config.type === 'x'` in a component or template (`AGENTS.md §2`
  *Data-Driven State*). Reference: `BusinessModeService` — `isReservationMode`, `isOrderMode`,
  `isAppointmentMode` (`core/services/business-mode/business-mode.service.ts:79`) and typed config
  signals such as `datePickerConfig` (`:103`) that templates bind to.

## 13. Routing & Navigation — moved

Every navigation rule is in `stack-navigation.md`. Two of them apply to any page, so they are stated here:

- **A route meant for repeat access is reachable from persistent chrome** (header icons, the nav row, the
  account menu) — an inline link in another page does not count.
- **A detail page that no nav entry reaches renders `<app-breadcrumb>` first**, built as a `computed()`
  `BreadcrumbItem[]`.
