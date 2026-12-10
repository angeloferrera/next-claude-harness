@AGENTS.md

# CLAUDE.md — {{PROJECT_NAME}}

{{PROJECT_DESCRIPTION}}

This file is the project contract. It applies to you and to every sub-agent. If a request
contradicts it, stop and ask. Rules marked **(BLOCKING)** have no exceptions.

## Sources, in order of precedence

1. This file and `AGENTS.md`.
2. Technical decisions: `docs/decisions.md` (TODO: create it or point to your ADRs).
3. Area specifications in `docs/specs/`.
4. Work plans in `docs/plans/<slug>.md`, with the `{{TASK_PREFIX}}-NNN` task board.
5. Product requirements (TODO: link your PRD, if any).

When two sources disagree, the higher one wins. If the conflict changes what you build, ask.

## Commands

```bash
{{COMMANDS}}
```

**Gate (BLOCKING):** `.claude/gate.sh` must pass before you say a piece of work is done. If you
touched routes, `next.config.*`, the proxy/middleware or dependencies, run `.claude/gate.sh --full`
(it adds the production build). The commands are defined once, in `.claude/harness.env`.

## Stack

Next.js App Router · React · TypeScript strict · Tailwind CSS · Zod · Vitest ·
{{PACKAGE_MANAGER}}. TODO: versions, database, auth provider, hosting, AI/email/payment SDKs.

**This may not be the Next.js you know.** Before using a Next.js API, read the guide for the
installed version: `node_modules/next/dist/docs/` when it exists, otherwise the official docs for
the version in `package.json`. Heed deprecation notices. Never mix conventions from different
majors (e.g. `middleware.ts` vs `proxy.ts`, old vs new caching APIs).

## Architecture

### Routes

```
TODO: the route tree and who can reach each branch
/                     → public
/(auth)/*             → sign-in, sign-up
/(app)/*              → signed-in area (auth checked in every page, action and handler)
/api/*                → route handlers (webhooks, cron, exports)
/dev/ui/*             → design system gallery, 404 in production
```

### Providers and shells

```
TODO: the provider tree, outermost first, and which layout mounts it
<html> → ThemeProvider → (app)/layout: SessionProvider → PermissionsProvider → AppShell
```

Server layouts fetch the session and pass it to client providers as props; providers never
re-fetch what the server already loaded. Each hook that reads a provider fails closed outside it
(returns "no access", never "full access").

### Feature flags

TODO: how unfinished features are gated (env flag, per-tenant flag, flag service), where flags are
read (server only), and how a flag is removed once the feature ships. Never ship "coming soon"
placeholders: implement the feature or hide its entry point behind a flag.

### Code layers

```
src/config/            versioned domain constants. No logic.
src/lib/<domain>/      domain logic, one domain per folder:
  types.ts             domain types
  schemas.ts           Zod schemas for external input (forms, query strings, files, stored JSON)
  <rule>.ts            pure functions: no I/O, no Date.now(), no process.env
  repository.ts        data access interface
  memory.ts            in-memory implementation (tests, demo mode, gallery)
  <db>.ts              real implementation, starts with import "server-only"
  service.ts           use cases: compose rules and repositories, dependencies injected
  actions.ts           Server Action logic, testable without Next
  server-actions.ts    thin "use server" wrappers: auth → Zod parse → service
src/components/ui/     design system primitives: rendering only, never domain logic
src/components/<area>/ domain components
src/app/               routes: read data, compose components, no business rules
```

- **Dependencies point down.** `app` → `components` → `lib` → `config`. `lib` never imports from
  `components` or `app`. Pure rules never import repositories, Next, the database client or SDKs.
- **Every repository has two implementations**, memory and real, sharing a contract test suite
  where possible.
- **Time is injected** (`now: () => Date`). No `new Date()` without arguments in `src/lib/` outside
  the composition root.
- **External input is validated with Zod at the boundary.** No `as Type` on unvalidated data.
- **No duplication.** Logic in two files → extract it into `lib/`. Domain strings → the glossary.

### Next.js rules

- **Server Components by default.** `"use client"` only where state, effects or browser events are
  needed, as low in the tree as possible. Pass serializable props, never secrets.
- **Server Actions and Route Handlers are public endpoints.** Each one authenticates, authorizes
  and parses its input with Zod before doing anything, even if the UI hides it.
- **Server-only code** (database, secrets, privileged SDKs) imports `server-only`. Environment
  variables are read and validated in one module, never scattered `process.env` reads.
- **`NEXT_PUBLIC_` is public.** Never put a secret behind that prefix (a hook warns).
- **Every route segment with data has `loading.tsx` and `error.tsx`**, plus `not-found.tsx` where
  ids come from the URL. Call `notFound()` for missing or foreign resources (uniform 404).
- **Per-request data** follows the caching model of the installed Next version (read the docs).
  Sensitive responses (exports, personal data) are never cached.
- `next/image` for images, `next/font` for fonts, `generateMetadata` for titles. No `<img>` with
  remote sources, no layout shift.

### Reference examples

Before creating something, read the closest existing example and copy its shape.

| Kind | Example |
|---|---|
| Domain module (rules + service + repositories) | TODO `src/lib/<domain>/` |
| Server Action (`actions.ts` + `server-actions.ts`) | TODO |
| Route Handler | TODO `src/app/api/.../route.ts` |
| Page with loading / empty / error | TODO `src/app/.../page.tsx` |
| Form (client component + action) | TODO |
| Test of a pure rule / of an action | TODO |

## Product invariants (BLOCKING)

TODO: the rules that make this product what it is and that no feature may break.
Write them as facts, with the reason. Examples of the kind of thing that belongs here:

- An LLM never decides X: it only does Y. If the model fails, a static fallback is used.
- Users of role A never see individual data of role B.
- A published version of the content is immutable: a correction is a new version.

## Security (BLOCKING)

- **Authorization:** every page, Server Action and Route Handler checks the session and the
  caller's rights before reading or writing data. Layouts are not a security boundary: check in
  the page, action or handler too. Ids from the URL or a form are checked against what the caller
  may access (no IDOR). UI permission gating is UX only.
- **Input:** Zod at every boundary (`safeParse`, never `parse` that throws into a 500), with length
  limits and closed enums.
- **Secrets:** never in code, tests or client components. `.env*` files are not edited (a hook
  blocks it): document new variables in `.env.example`.
- **Logs:** never emails, names, tokens, passwords or free text. Only ids and counts (a hook warns).
- **Output:** no `dangerouslySetInnerHTML` with data. Errors shown to users carry no internal
  detail; invalid, expired and foreign tokens or ids all get the same 404.
- **Database:** parameterized queries or the ORM only. TODO: row-level security, roles, tenancy.
- **Abuse:** rate limiting on public endpoints that send email, accept tokens or call paid APIs.
  Webhooks verify their signature; cron routes check their secret.
- **Production:** never apply migrations to production, push to the main branch, change production
  environment variables or delete data without the user's explicit confirmation in this conversation.

### Sessions and cookies

TODO: the auth provider and where the session lives. Whatever the provider:

- **Session tokens never reach client JavaScript**: not in response bodies, URLs, `localStorage` or
  `sessionStorage`. Browser storage holds only transient UI state.
- **Session cookies:** `HttpOnly`, `Secure`, `SameSite=Lax` (or `Strict` when no cross-site entry
  link must keep the session), `Path=/`, no `Domain` unless subdomains must share it (prefer the
  `__Host-` prefix). `Max-Age` matches the real session lifetime.
- **Cookies are written in one module** (TODO: path), never ad hoc in handlers.
- **On 401:** clear the session and send the user to sign-in with a `from` parameter
  (relative paths only). Never retry a 401 in a loop.
- **One-time tokens** (invites, password reset, magic links): high entropy, stored hashed, expiring,
  single use, removed from the URL after use (`history.replaceState`).
- **Passwords:** minimum length TODO (≥ 12 recommended), strength feedback, correct `autoComplete`
  (`current-password` / `new-password`).

### CSRF and request integrity

- Server Actions get Next.js's built-in origin check: keep `serverActions.allowedOrigins` minimal.
- **Route Handlers that change state** (POST/PUT/PATCH/DELETE) check the `Origin` header against the
  app's own origin, or require a custom header the browser cannot send cross-site
  (e.g. `X-Requested-With`) added by the shared client.
- Never change state on GET.

### Route Handler checklist

Every Route Handler:

1. Authenticates and authorizes first (public handlers say so in their opening comment).
2. Parses params, query and body with Zod `safeParse`; returns **422** with field errors on failure.
3. Calls a service; never contains business rules.
4. Returns sensitive data with `Cache-Control: no-store` and `X-Content-Type-Options: nosniff`.
5. Maps errors to status codes without leaking internals (401, 403, 404, 409, 422, 500).

### Proxy / middleware

`proxy.ts` (or `middleware.ts` on older versions) only routes: it checks that a session cookie
exists to redirect signed-out users to sign-in and signed-in users away from public-only pages.
It makes no data or authenticated backend calls and is never the only authorization check.

### Talking to a separate backend

TODO, delete if there is none. The browser never calls the backend directly and never sees its URL
or credentials: client code goes through one client (TODO: e.g. `src/lib/api/client.ts` →
`/api/proxy/*`), server code through one server fetcher (TODO: `src/lib/api/server.ts`). The backend
URL is a server-only variable. Types mirror the backend contract and are never guessed: read the
contract (OpenAPI, the backend model) before writing a type.

### Security headers

Set in `next.config.*` for every route: `X-Content-Type-Options: nosniff`,
`Referrer-Policy: strict-origin-when-cross-origin`, `frame-ancestors 'none'` (or an allowlist),
`Permissions-Policy` for unused features. TODO: Content-Security-Policy, starting in report-only.

## Data and migrations

- One migration per change, forward only, idempotent where possible.
- New tables: constraints on enumerated values, foreign keys with an explicit delete behavior,
  a comment on their purpose. TODO: project-specific rules (RLS, retention, tenancy).
- JSON columns have a Zod schema and are validated on write and on read.
- Database types and the migration test are updated in the same change.

## UI and design system

Default kit: **shadcn/ui** on Radix primitives in `src/components/ui/`, **lucide-react** icons,
**sonner** toasts, **React Hook Form + Zod** forms. TODO: replace any of these you do not use.

- **`src/components/ui/` is pure UI.** Never add domain logic, data fetching or permission checks
  there. Compose primitives in feature components. If a primitive is missing, add it there and
  show it in the `/dev/ui` gallery with sample data.
- **Design tokens only** (TODO: where the Tailwind theme / CSS variables live). No palette classes
  like `bg-red-500`, no arbitrary values for colors, shadows or radii (a hook warns).
- **Shared UI patterns are components**, never re-implemented inline: `PageHeader`, `EmptyState`,
  `ErrorState`, `ConfirmDialog`, `SettingsRow` (TODO: real names and paths once they exist).
- Accessibility: a label on every field, visible focus, contrast ≥ 4.5:1 for text and ≥ 3:1 for
  controls, real table headers, `autoComplete` set on every form input, no information conveyed by
  color alone, every icon-only button has an `aria-label`.
- Responsive and mobile-first: usable at 375px wide; TODO which areas must be fully usable on mobile.

### Page layouts

Every page follows one of these shapes (TODO: adjust widths and names to the project):

| Page type | Shape | Max width |
|---|---|---|
| List / CRUD | `PageHeader` (title + one-line description + primary action on the right) → toolbar (search, filters) → table or cards → pagination | `max-w-6xl` |
| Detail | header with title, status and actions → sections stacked vertically | `max-w-4xl` |
| Settings | flat rows (`label` + description on the left, control on the right) separated by `border-b`, no card wrappers, save action in the header | `max-w-3xl` |
| Form / wizard | one column, steps visible, primary action bottom-right | `max-w-xl` |

### Loading: skeletons (MANDATORY)

Skeletons anticipate the real UI; they are not generic placeholders.

1. **Mirror the real layout.** A page with header + sidebar + content gets a skeleton with header +
   sidebar + content. Three full-width bars are only acceptable for plain table rows.
2. **Match real dimensions.** If the real element is `h-9 w-32`, the placeholder is `h-9 w-32`.
3. **Reuse the same wrappers and classes** (border, padding, grid, flex direction): copy the layout
   shell of the real component and replace text and controls with `<Skeleton>`.
4. **Separate file** (`<feature>-skeleton.tsx`, next to the component) when it exceeds ~30 lines or
   has several regions. Route segments use it in `loading.tsx` or as the `Suspense` fallback.
5. **Reset on key change.** When a route param changes in a client view, show the skeleton again
   instead of flashing the previous record.
6. **Use the `<Skeleton>` primitive**, never a hand-rolled animated div.
7. **No skeleton for instant operations** (< 200ms perceived): only when network or I/O is involved.
   Buttons show a spinner (`Loader2`) and are disabled while pending.

Anti-patterns: one `h-screen` skeleton for the whole page; a centered skeleton for a left-aligned
layout; skeleton and empty state visible together.

```tsx
/** Skeleton for the project list: header + toolbar + rows. Mirrors ProjectList. */
import { Skeleton } from "@/components/ui/skeleton";

const ROWS = Array.from({ length: 6 });

export function ProjectListSkeleton() {
  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <Skeleton className="h-8 w-48" />
        <Skeleton className="h-9 w-32" />
      </div>
      <Skeleton className="h-9 w-72" />
      <div className="divide-y rounded-lg border">
        {ROWS.map((_, i) => (
          <div key={i} className="flex h-12 items-center gap-3 px-4">
            <Skeleton className="size-6 rounded-full" />
            <Skeleton className="h-4 flex-1" />
            <Skeleton className="h-4 w-20" />
          </div>
        ))}
      </div>
    </div>
  );
}
```

### Empty states (MANDATORY)

1. **Always the shared `EmptyState`** (`{ icon, title, description, action? }`), never a bare
   `<p>No data</p>`.
2. **Three cases, three copies:**
   - **No data yet:** what will appear here + primary action ("Create your first project").
   - **No results:** "No results for '{query}'" + secondary action "Clear filters".
   - **No permission:** what is missing and who can grant it, no action.
3. **Hide the action when the user may not perform it.**
4. **Render it where the data would be**, below the toolbar, so search and filters stay usable.
5. **Never during loading** (skeleton first) and **never for errors** (a failed request shows
   `ErrorState` with the cause and a retry action; route errors land in `error.tsx`).

```tsx
<EmptyState
  icon={FolderOpen}
  title="No projects yet"
  description="Projects group your tasks and files. Create one to get started."
  action={canCreate ? <Button size="sm" onClick={openCreate}><Plus className="size-4" /> New project</Button> : undefined}
/>
```

### Feedback and errors

- Success and failure of user actions: one toast (`toast.success` / `toast.error`), one sentence.
  Never `alert()`, never `console.log` as feedback, never an error swallowed without UI.
- Form errors next to the field (`FormMessage`), plus a form-level message for server errors.
- Destructive actions go through `ConfirmDialog` with specific copy that names the object and what
  will be lost ("Delete 'Q3 report'? Its 12 files will be removed permanently."), never a generic
  "Are you sure?".
- Never show raw error messages, stack traces or ids to users.

### Dialogs

- Opening a dialog resets its form; closing it discards unsaved state.
- Footer: secondary action (`Cancel`, ghost or outline) on the left, primary on the right; Cancel is
  always available, the primary is disabled while submitting.
- Width `max-w-[calc(100vw-2rem)] sm:max-w-md` (wider only for real content needs); focus is
  trapped inside (Radix does it) and returns to the trigger on close.
- One task per dialog. A multi-step flow shows the steps; more than ~3 steps becomes a page.

### Interaction states

| State | Classes / behavior |
|---|---|
| Hover on clickable rows and items | `hover:bg-muted` (or `hover:bg-accent`) |
| Keyboard focus | `focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2` |
| Disabled | `disabled:opacity-50 disabled:cursor-not-allowed`, plus the reason in a tooltip when not obvious |
| Pressed (large CTAs only) | `active:scale-[0.98]` |
| Transitions | `transition-colors` by default; panels and drawers `transition-[opacity,transform] duration-300` |
| Toggles | `aria-pressed` (or a switch with `role="switch"`) |

Respect `prefers-reduced-motion`: no movement-based animation without a reduced alternative.

### Responsive

- Mobile-first; everything works at **360px** wide.
- Fields stack on mobile and sit side by side from `md:`. Tables become cards or scroll horizontally
  inside their container, never the page.
- Sidebars become drawers below `lg`. Detail views with tabs show the tabs on mobile only.
- Touch targets at least 40×40px.

### Typography

Defaults for a dense application UI (TODO: adjust to the brand):

| Element | Classes |
|---|---|
| Page title (`h1`, one per page) | `text-2xl font-semibold tracking-tight` |
| Section title (`h2`) | `text-lg font-semibold` |
| Group label | `text-xs font-medium uppercase tracking-wide text-muted-foreground` |
| Body | `text-sm`; long-form reading content `text-base leading-relaxed` |
| Field label | `text-sm font-medium` |
| Helper / secondary text | `text-sm text-muted-foreground` |
| Numbers in tables | `tabular-nums text-right` |

- Fonts through `next/font` only, at most 2 families and 3 weights. No arbitrary sizes (`text-[13px]`).
- Form inputs are at least 16px on mobile (`text-base md:text-sm`) to avoid zoom on focus.
- Heading levels never skip.

### Icons

lucide-react only. Sizes: inline and buttons `size-4`, navigation `size-4`, empty states `size-8`
inside a `size-16 rounded-2xl bg-muted` container. Decorative icons are `aria-hidden`.

### Text length

- Reading width at most ~70 characters (`max-w-prose`).
- UI paragraphs at most 3–4 lines; longer explanations go behind "Learn more" or in docs.
- Page titles under ~60 characters; descriptions one sentence; button labels 1–3 words starting with
  a verb; toasts and errors one sentence (what happened + what to do).
- Long user content is truncated (`truncate` / `line-clamp-*`) with the full value available in a
  tooltip or detail view. Test layouts with the longest realistic string, not the sample one.

### Copy

TODO: language, tone, form of address, terms to use and to avoid. Short sentences, no jargon, no
internal ids shown to users.

### i18n

TODO: delete this section if the app has one language. Otherwise (defaults for next-intl, adapt):

- **No hard-coded user-facing strings in JSX**, including labels, placeholders, `aria-label`,
  toasts and error messages. "Translate later" is not allowed.
- **Every key exists in every locale file** (`messages/<locale>.json`), added in the same change.
  A hook checks key parity whenever a locale file is written; the `i18n-add` skill adds keys to
  all locales at once.
- One namespace per feature; shared words (save, cancel, error, retry) live in `common`.
- Counts use ICU plurals (`{count, plural, =0 {…} one {…} other {…}}`), never string concatenation.
- Client components use `useTranslations("ns")`, Server Components `getTranslations("ns")`.
- Dates, numbers and currencies are formatted through the i18n formatter for the active locale.

## Components (ENFORCED)

### Size and splitting

- **Target 80–150 lines per file, hard limit 250** (tests 400; `components/ui/` and generated files
  excluded). A hook warns above the limit: split immediately, do not postpone.
- **One component per file**, named after the file (`invite-member-dialog.tsx` →
  `InviteMemberDialog`). Small private sub-components used only there may stay in the same file.
- **A page composes sections.** Each section of a page and **every dialog** lives in its own file in
  the same folder.
- **JSX stays declarative.** No business logic in JSX: derive values above the `return`, move logic
  into a hook (`use-<thing>.ts`) or a pure function in `src/lib/`.
- **Props drilling at most 2 levels**: beyond that use composition (`children`, slots) or context.
- **More than ~7 props or several boolean flags** means the component does too much: split it or
  use variants.
- Logic shared by two components goes to `src/lib/` or a shared hook, never copied.

```
src/app/(app)/settings/profile/
├── page.tsx                      # loads data, composes the sections
├── loading.tsx                   # ProfileSkeleton
├── account-section.tsx           # read-only account info
├── change-password-section.tsx   # password form
├── two-factor-section.tsx        # 2FA status + enable/disable
├── enable-two-factor-dialog.tsx  # multi-step setup dialog
└── disable-two-factor-dialog.tsx # confirmation dialog
```

### Comments (ENFORCED)

1. **Every source file starts with a one-line JSDoc** saying what the file does and what it does
   NOT do. It may sit above or below a `"use client"` / `"use server"` directive. A hook warns when
   it is missing.

   ```tsx
   /** Invite member dialog: validates emails and sends invites. Does NOT manage roles. */
   ```

2. **Props of exported components are a named type** (`type InviteMemberDialogProps`) with a short
   JSDoc on any prop whose meaning is not obvious from its name and type:

   ```tsx
   type InviteMemberDialogProps = {
     /** Team the invites are sent for. */
     teamId: string;
     /** Called after at least one invite was sent; receives how many. */
     onInvited?: (count: number) => void;
   };
   ```

3. **Exported functions and hooks with non-obvious behavior** get a JSDoc: what they return, when
   they throw or return an error, side effects.
4. **Inline comments explain why**, never what: a business rule, a workaround with its link, a
   constraint that is not visible in the code. A comment that restates the code is deleted.
5. **No commented-out code** and no `TODO` without a reason and a plan reference.

## React patterns

### Server and client

- Server Components fetch data and pass it as props; client components receive data, they do not
  re-fetch what the server already has.
- `"use client"` only in files that use state, effects, event handlers or browser APIs, as leaves.

### Forms

React Hook Form + Zod, one schema shared by the client form and the Server Action:

```tsx
const form = useForm<ProjectInput>({ resolver: zodResolver(projectSchema), defaultValues: { name: "" } });

<Form {...form}>
  <form onSubmit={form.handleSubmit(onSubmit)}>
    <FormField control={form.control} name="name" render={({ field }) => (
      <FormItem>
        <FormLabel>Name</FormLabel>
        <FormControl><Input autoComplete="off" {...field} /></FormControl>
        <FormMessage />
      </FormItem>
    )} />
    <Button type="submit" disabled={form.formState.isSubmitting}>Create</Button>
  </form>
</Form>
```

The Server Action parses the same schema again: client validation is UX, server validation is security.

### Hooks, effects and state

- **Effects are a last resort.** Derive values during render; fetch on the server; handle events in
  handlers. Use an effect only to sync with something outside React.
- **Every effect that starts async work cleans up**: a `cancelled` flag or an `AbortController`,
  plus cleared timers, intervals and listeners. No state updates after unmount.
- **Stable dependencies**: destructure what you use (`const { setValue } = form`) instead of
  depending on the whole object; never silence `react-hooks/exhaustive-deps` without a reason.
- **Async handlers** are named functions called as `void handleSubmit()`, not inline async lambdas.
- **State lives as low as possible**; lift it only when two siblings need it. URL state (filters,
  tabs, pagination) lives in search params so it survives reloads and can be shared.
- **A read hook used by several components** dedupes its requests (shared cache or a single
  provider): the same GET must not fire twice for one screen.
- **Updates are immutable:** spread into new objects and arrays, never mutate state or props.
- **Async handlers passed as props** are wrapped in `useCallback` when the child is memoized or
  uses them in an effect.

### Mutations

- **Server Actions or the shared API client only**, never ad-hoc `fetch` calls scattered in
  components.
- After a successful mutation, refresh what changed (`revalidatePath` / `revalidateTag` /
  `router.refresh()` per the installed Next version) instead of patching unrelated local state.
- **Optimistic updates** for quick, likely-to-succeed actions (toggle, rename, reorder, follow):
  apply immediately, call the server, and on failure **roll back** and show `toast.error`. When the
  server answers "already in that state" (e.g. 409 on follow, 404 on unfollow), keep the optimistic
  state and show nothing. Use React's `useOptimistic` where it fits.
- Slow or destructive actions are not optimistic: show a pending state and wait for the server.
- Every mutation has a `try/catch` (or result check) that ends in user feedback.

### Permissions in the UI

Hide or disable controls the user may not use, through one helper (TODO: e.g.
`can(user, "create", "project")`). This is UX only: the server action or handler always enforces
authorization again.

- The list of actions and resources lives in one typed module (TODO: path), mirrored from the
  server's permission catalog, never re-typed as strings in components.
- Check a permission in the **scope where it is granted**: a permission given per project (or per
  workspace) is checked where that project is loaded, not in a global shell where the answer would
  be wrong.
- Missing `read` permission shows the "no permission" empty state, not an error.

## Code style

- **Functions under 50 lines, nesting at most 3 levels** (use early returns).
- Domain terms come from the glossary (TODO: path, e.g. `src/lib/glossary.ts`). One concept, one name.
- Names: components `PascalCase`, functions and variables `camelCase`, constants `UPPER_SNAKE`,
  files `kebab-case`, hooks `useThing` in `use-thing.ts`. Booleans read as questions (`isOpen`,
  `hasAccess`). Event props `onThing`, handlers `handleThing`.
- **Import order:** React → Next → third-party → `@/lib` → `@/components` → relative → types.
  Use the `@/` alias, never long `../../..` chains.
- Prefer immutable data: return new objects, do not mutate arguments or props.
- Errors: domain functions return typed results or throw typed errors; entry points translate them
  into user messages. Never swallow an error silently.
- **Enforce rules with tools when possible:** a rule that ESLint (`no-restricted-syntax`,
  `no-restricted-imports`) or a test can check should be one, not only a line here.

### Dates and timezones

One rule per kind of value. Format and parse only through the shared helpers (TODO: path).

| Kind | Examples | Stored / sent as | Shown as |
|---|---|---|---|
| Timestamp | `createdAt`, `updatedAt` | ISO string in UTC, unchanged | date and time in the user's timezone (TODO: user setting → org default → browser) |
| Calendar day | due date, birthday, start date | `yyyy-MM-dd`, no timezone, never shifted | the same day for every viewer |
| Relative period | "today", "last 7 days" in saved filters | the period name, not resolved dates | resolved when read, in the reference timezone (TODO) |

- "Today" and "overdue" for team data use one reference timezone (TODO: org or user), so the whole
  team sees the same state.
- Forbidden outside the helpers: `new Date(iso)` piped into formatting, `toLocaleDateString()` /
  `toLocaleTimeString()`, `toISOString()` on a local date to build a day, arithmetic on
  `getTimezoneOffset()`. `new Date("2026-03-01")` is UTC midnight: it shows the previous day west
  of UTC.

### Cleanliness

- No dead code, unused exports, unused dependencies or commented-out code: delete it, git keeps it.
- No `console.log` left behind, no `any`, no `@ts-ignore` / `eslint-disable` without
  `-- reason` (a hook warns).
- No `TODO` without a reason and an owner or a plan reference.
- Leave the files you touch at least as clean as you found them; do not reformat unrelated code
  in the same change.

## Performance

- Fetch on the server, in parallel (`Promise.all`), close to where data is used. No request
  waterfalls; no fetching in client effects when a Server Component can do it.
- Stream slow parts with `Suspense` instead of blocking the whole page.
- Queries: select only needed columns, paginate lists (TODO: default page size), index the columns
  you filter and sort on, no N+1 (load relations in one query).
- Client bundle: keep `"use client"` leaves small, import heavy libraries dynamically
  (`next/dynamic`) only where used, no full-library imports for one helper.
- Images through `next/image` with explicit size and `remotePatterns`; fonts through `next/font`,
  never a font CDN. Barrel-heavy libraries listed in `optimizePackageImports`.
- Targets: LCP < 2.5s, INP < 200ms, CLS < 0.1 on a mid-range phone. TODO: how you measure them.
- Measure before optimizing; state the numbers in the report when performance was the goal.

### Requests from the client

- **No duplicate requests.** A read hook mounted by more than one component keeps a module-level
  cache plus an in-flight map, so concurrent callers share one promise (or use one query library,
  TODO: e.g. TanStack Query, consistently). Check the network panel on the screens you touched.
- **Never fetch a whole collection to resolve a few ids.** Batch lookups made in the same tick
  into one `?id=in(…)` request through one shared store.
- **Lists get display values in the same response** (joined or hydrated server-side), never one
  request per row or per cell. N rows × M columns of fetching hooks is a request storm.
- **Lazy by default inside lists:** pickers, popovers and previews fetch only when opened (an
  `enabled` flag tied to `onOpenChange`).
- Search inputs are debounced (~300ms) and cancel the previous request.
- Long lists (> ~200 rows) are paginated or virtualized.

## Tests (TDD)

- Failing test first, then the code, then the refactor.
- Pure functions get table tests with edge cases: empty, null, exact threshold, maximums.
- Services are tested with the in-memory repositories.
- Server Actions are tested through `actions.ts`, including invalid input and unauthenticated or
  unauthorized callers.
- Components: assert text, roles and values (Testing Library). No markup snapshots.
- TODO: Playwright for the critical flows, if used.

## Final checklist (BLOCKING)

Before saying "done":

1. **Gate:** `.claude/gate.sh` green (`--full` if routes, config or dependencies changed).
2. **Architecture:** layers respected, pure rules without I/O, two repository implementations,
   Zod at boundaries, no duplication.
3. **Security:** auth in every new page, action and handler; Route Handler checklist applied;
   CSRF check on state-changing handlers; no tokens in bodies, URLs or browser storage; no secrets
   in client code; no personal data in logs; sensitive responses not cached.
4. **Pattern consistency:** the page uses one of the declared layouts; same loading (skeleton,
   button spinner), empty (`EmptyState`, three cases), error (`ErrorState`, toast) and permission
   patterns as the rest of the app; same import order and error handling.
5. **UI:** design system primitives and tokens, accessibility, typography and text length rules,
   gallery entry, copy (and every locale file, if translated).
6. **Components:** one per file, sections and dialogs split, no logic in JSX, props typed and
   documented, effects cleaned up.
7. **Logic:** mutations with feedback and rollback where optimistic; dialogs reset; dates through
   the helpers; i18n keys in every locale (if translated).
8. **Performance:** no waterfalls, no N+1, no duplicate or per-row requests, small client leaves.
9. **Files:** under the line limits, opening JSDoc present, nothing dead or commented out.
10. **Verified:** gate output read, UI checked in the browser or the manual checks listed, changelog
    entry for user-visible changes.
11. **Honest report:** what is done, what was deferred and why, what is not verified.

## Way of working

1. **Plan first.** Anything beyond a one-line fix starts with a plan: goal, files, steps, risks,
   how it will be verified. For a feature, `/new-feature` writes it in `docs/plans/`. For a small
   change the plan is one sentence, but it exists.
2. **Ask only what changes the outcome.** Product choices go to the user; technical choices you
   make yourself and explain.
3. **Small steps, gate after each.** Never stack changes on a red gate. Never say "the build
   should pass": run it.
4. **Verify in the browser** for UI work when the app can run locally (dev server, Playwright or a
   browser tool, with a screenshot of the result). If it cannot run (no credentials, no data), say
   so and list what to check by hand.
5. **Stay in scope.** A pre-existing bug found along the way goes in the report, not in the diff.
6. **Never fake it.** A missing backend endpoint, decision or credential is reported and the part
   marked deferred, never simulated with mocks or "coming soon" placeholders.
7. **Contradictory request?** Pick the interpretation that is safest for the user, say which one.
8. **Report honestly.** Done, deferred, not verified. Never claim a check you did not run.

### Requests to other teams

When the work needs something another team owns (backend endpoint, design asset, infrastructure),
say what is needed in the conversation; open a ticket only with the user's approval. **Describe the
problem and the need, not the solution**: what the user cannot do, what data is missing, which
screen is blocked. The owning team decides endpoints, fields and schemas.

### Changelog

Every user-visible change gets an entry, written for users (what they can now do, not how it was
built). `/make-changelog` drafts it from the diff into `CHANGELOG.md` under `Unreleased`
(TODO: or your own changelog system). Invisible changes (refactors, tests) need none.

## Agent team

For non-trivial work (more than two files or a new route) use the role-based flow. Agents live in
`.claude/agents/`:

| Agent | Role |
|---|---|
| `builder` | Implements one `{{TASK_PREFIX}}-NNN` task in TDD, following this file |
| `simplifier` | Splits oversized files, extracts duplication, removes dead code, flattens nesting |
| `architect-reviewer` | Layers, Server/Client boundary, contracts, duplication, cleanliness, tests |
| `security-reviewer` | Auth on actions and handlers, input, secrets, personal data, invariants |
| `ux-reviewer` | Design system, states, accessibility, typography, text length, copy (UI work) |
| `performance-reviewer` | Data fetching, queries, bundle, rendering, Core Web Vitals |

Order: builder → `simplifier` → reviewers in parallel (UX only for UI work, performance for
data fetching, queries or new pages) → fix every CRITICAL and HIGH → re-run the reviewer that found
a CRITICAL → gate. `/new-feature` writes the plan, `/build-feature` executes it, the `pr-check`
skill runs the final checklist.

### Rules for sub-agents

- **Parallel by default** for independent work: exploration of separate areas, multi-dimension
  reviews, tasks on disjoint files. Sequential when one task needs another's output.
- **Exclusive file scope.** Every agent that writes gets an explicit list of files it owns; two
  agents never write the same file. Shared files are changed by the orchestrator, at the end.
- **No git on the shared worktree.** Sub-agents never run `git stash`, `checkout`, `reset`,
  `commit` or `push`: it destroys other agents' work. Use separate worktrees when isolation is needed.
- **A complete brief.** Each agent receives: goal, files it owns, acceptance criteria, the docs to
  read (`CLAUDE.md` plus the relevant spec), and the report format expected back.
- **Reviewers do not edit.** They return findings with file:line, severity and a fix; the builder
  or the orchestrator applies them.
- **Verify, don't trust.** The orchestrator re-runs the gate after the agents finish, and reads the
  diff before reporting.
- **Loop limits.** At most 3 builder ↔ reviewer rounds per task; then stop and ask the user whether
  to reduce scope or accept the remaining findings as debt. At most 1 discovery round per plan:
  fill gaps with targeted reads instead of relaunching agents. An agent that errors or stalls is
  reported, not retried forever.
- **Order matters.** If the gate is red after the builder, send the errors back to the builder;
  do not run reviewers on code that does not build.

## Documentation index

Read the relevant document before touching an area.

| Document | When to read it |
|---|---|
| `docs/specs/<area>.md` | Before building anything in that area |
| `docs/plans/<slug>.md` | When executing or resuming a plan |
| TODO `docs/architecture.md` | Before structural changes |
| TODO `docs/env.md` | Before adding an environment variable |

## Known technical debt

TODO: files above the line limit, known shortcuts, areas to avoid copying. Fix them when you
touch them; never copy their patterns.

## Open decisions

TODO: questions not settled yet. Do not decide them silently: ask.
