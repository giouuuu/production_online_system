# Next.js Admin Migration Blueprint

## Goal

This document defines a practical migration path for moving the **admin-facing features** of the current Flutter application into a **Next.js application**, with emphasis on:

- UI architecture
- frontend folder structure
- routing strategy
- state management
- data access patterns
- phased migration approach

The goal is not to rewrite everything at once. The goal is to create a **clean admin web app first**, while keeping the current Flutter codebase as the source of truth for business flows during migration.

---

## Current Flutter Baseline

The current app is organized in a fairly clear feature-first shape:

- `lib/app/config/app_router.dart`
  Purpose: route definitions and shell module structure
- `lib/app/state/app_session_controller.dart`
  Purpose: global authenticated session, warehouse selection, route permissions
- `lib/app/widgets/dashboard_shell_scaffold.dart`
  Purpose: shell layout with top bar, rail/sidebar, content panel
- `lib/app/widgets/session_action_bar.dart`
  Purpose: notifications, profile menu, warehouse switching
- `lib/dependencies_injection.dart`
  Purpose: DI wiring with `get_it`
- `lib/features/auth/2_presentation/screens/admin_roles_screen.dart`
  Purpose: warehouse-scoped roles admin
- `lib/features/auth/2_presentation/screens/admin_users_screen.dart`
  Purpose: warehouse-scoped users admin

### Important architectural traits in the Flutter app

- Feature-first organization
- UI screens directly calling domain services in many places
- Session stored globally via `AppSessionController`
- Warehouse is a central context boundary
- Allowed routes are driven by session permissions
- Shell navigation is module-based, not just flat pages

These are the exact ideas we should preserve in Next.js, even if the implementation changes.

---

## What Should Be Migrated First

For the Next.js admin application, the best first migration slice is:

1. Authentication shell and session bootstrap
2. Warehouse selection
3. Admin users
4. Admin roles
5. Shared dashboard shell and admin navigation

Why this is the right first slice:

- Admin pages are naturally web-friendly
- They are CRUD-heavy and table-heavy
- They benefit from browser layout more than mobile-native patterns
- They rely on session, permissions, and warehouse context, which are foundational for the rest of the web migration

---

## Recommended Target Stack

Use this stack unless there is a strong reason not to:

- Framework: `Next.js` with App Router
- Language: `TypeScript`
- Styling: `Tailwind CSS` plus a small local design system layer
- Components: custom app components or `shadcn/ui` as a base
- Data fetching and mutations: `Server Components` + `Server Actions`
- Global client state: `Zustand`
- Forms: `React Hook Form` + `Zod`
- Auth/backend: `Supabase`
- Tables: `TanStack Table`

### Why this stack

- `Next.js App Router` gives strong page/layout boundaries
- `Server Components` keep route-level data loading simple
- `Server Actions` fit admin CRUD flows well
- `Zustand` is a clean replacement for session-style app state
- `React Hook Form` is excellent for role creation, invites, filters, and detail forms
- `Zod` gives a clean schema layer that can match server DTOs

---

## Recommended Next.js App Structure

```text
src/
  app/
    (public)/
      login/
        page.tsx
    (protected)/
      layout.tsx
      warehouse-selection/
        page.tsx
      admin/
        layout.tsx
        users/
          page.tsx
        roles/
          page.tsx
        roles/
          [roleId]/
            page.tsx
      production/
      inventory/
      warehouse/

  features/
    admin/
      actions/
        get-admin-users.ts
        get-admin-roles.ts
        invite-user.ts
        create-role.ts
        update-role-access.ts
      components/
        admin-users-table.tsx
        admin-role-list.tsx
        role-detail-tabs.tsx
        create-role-dialog.tsx
        invite-user-dialog.tsx
      hooks/
        use-admin-filters.ts
      schemas/
        invite-user.schema.ts
        role.schema.ts
      types/
        admin-user.ts
        admin-role.ts
      utils/
        admin-route-guards.ts

    session/
      store/
        session-store.ts
      hooks/
        use-session.ts
      lib/
        resolve-initial-route.ts
        route-permissions.ts

    shell/
      components/
        app-shell.tsx
        app-sidebar.tsx
        app-topbar.tsx
        session-action-bar.tsx

    warehouse/
      actions/
      hooks/
      components/

  lib/
    supabase/
      client.ts
      server.ts
    auth/
      get-session-user.ts
    utils/
      cn.ts
```

---

## Migration Architecture Recommendation

### 1. Keep feature-first organization

Do not move to a generic `components/` and `services/` dump.

Instead:

- `src/features/admin/...`
- `src/features/session/...`
- `src/features/shell/...`
- `src/features/warehouse/...`

This preserves the strongest part of the current Flutter structure.

### 2. Separate server state from app state

This is the biggest architectural improvement to make during migration.

In Flutter today:

- screen state
- session state
- remote-loaded data

are often mixed inside screens.

In Next.js:

- **Server-fetched route data** goes in `Server Components`
- **Writes and secure mutations** go in `Server Actions`
- **Session/app context** goes in `Zustand`
- **Local UI state** stays in component state

This separation will make the admin web app much easier to scale.

### 3. Make warehouse context a first-class boundary

In the Flutter app, admin screens are warehouse-scoped:

- roles depend on `selectedWarehouse`
- users depend on `selectedWarehouse`
- allowed routes depend on session and warehouse

In Next.js, do not hide this.

Represent it explicitly in one of these ways:

1. Session store with `selectedWarehouseId`
2. URL segment or query param
3. Both

Recommended approach:

- Keep `selectedWarehouseId` in the session store
- Reflect it in the URL when useful for deep-linking

Example:

- `/admin/users?warehouse=wh_123`
- `/admin/roles?warehouse=wh_123`
- `/admin/roles/role_456?warehouse=wh_123`

---

## Recommended State Management Model

## Global App State: Zustand

Use Zustand for state that behaves like `AppSessionController`.

### What belongs in the session store

- authenticated user profile
- selected warehouse
- available warehouses
- allowed route locations or permission keys
- loading state for warehouse switching
- initial/default post-login route

### Example store shape

```ts
type SessionState = {
  user: AuthUserProfile | null
  selectedWarehouse: WarehouseSummary | null
  availableWarehouses: WarehouseSummary[]
  allowedRoutes: string[]
  isSwitchingWarehouse: boolean
  initialRoute: string

  setUser: (user: AuthUserProfile | null) => void
  setSelectedWarehouse: (warehouse: WarehouseSummary | null) => void
  setAvailableWarehouses: (warehouses: WarehouseSummary[]) => void
  setAllowedRoutes: (routes: string[]) => void
  setSwitchingWarehouse: (value: boolean) => void
  clearSession: () => void
}
```

### Why Zustand here

- It maps naturally from `AppSessionController`
- It avoids React context overuse
- It is easy to consume in shell, top bar, and guards

---

## Server Data and Mutations

Use Server Components and Server Actions for:

- fetching warehouse roles
- fetching warehouse users
- fetching notifications
- fetching role details
- mutations like invite user, create role, assign menu access

### Recommended split

- Use **Server Components** for initial route data
- Use **Server Actions** for mutations
- Use **local client state** for interaction-only state
- Add `TanStack Query` only later if you need cache-heavy live interactions

### Good fit for Server Components

- admin users page initial table load
- admin roles page initial table load
- role detail page initial permissions and assignments
- warehouse selection page initial options

### Good fit for Server Actions

- invite user
- create role
- update role metadata
- update role menu access
- accept or decline invite
- switch warehouse

### Revalidation rules

- use `revalidatePath('/admin/users')` after user mutations
- use `revalidatePath('/admin/roles')` after role list mutations
- use `revalidatePath('/admin/roles/[roleId]')` after role detail mutations
- refresh the Zustand session store only when the mutation changes session context

---

## Local UI State

Keep local UI state inside components for:

- modal open/close
- form tabs
- search input draft text
- view mode toggles
- selected row in a table

Do not put this into Zustand unless it truly needs to survive route changes.

---

## Routing Strategy in Next.js

The current Flutter router has:

- module-level grouping
- subroutes per module
- access control based on allowed routes

That should map to:

- app layouts for shell grouping
- middleware or server checks for auth
- client-side permission checks for nav visibility

### Recommended route grouping

- `(public)` for unauthenticated flows
- `(protected)` for authenticated app shell
- `/admin/...` for admin pages
- `/warehouse-selection` as a required post-login checkpoint

### Route guard behavior

At runtime:

1. If not authenticated -> send to `/login`
2. If profile incomplete -> send to `/complete-profile`
3. If warehouse not selected -> send to `/warehouse-selection`
4. If route not allowed -> redirect to first allowed admin route

This mirrors the Flutter route/session behavior closely.

---

## UI Migration Recommendations

## 1. Rebuild the shell first

The current app has a strong shell pattern:

- top bar
- sidebar / module rail
- content panel
- session action area

This should be rebuilt as shared React components before the admin pages.

### Recommended shell components

- `AppShell`
- `AppSidebar`
- `AppTopbar`
- `SessionActionBar`
- `WarehouseSwitcher`
- `NotificationMenu`
- `ProfileMenu`

### Why first

Admin pages will feel coherent immediately if they land inside a stable shell.

---

## 2. Rebuild admin pages as web-native, not Flutter-shaped

Do not copy Flutter screen layout 1:1.

Instead:

- use sticky toolbars where useful
- use proper data tables for desktop
- use side panels or tabs for role details
- use dialogs/drawers for create and invite flows

### Suggested admin users UI

- top toolbar with title, warehouse context, search, invite button
- desktop-first users table
- row actions menu
- invite user dialog
- role badges per user

### Suggested admin roles UI

- top toolbar with title, search, create role
- roles table or split list/detail view
- detail route per role
- menu access matrix in tabs or grouped accordions

---

## 3. Preserve warehouse context visually

Since the admin surface is warehouse-scoped, the selected warehouse should remain visible in the shell.

Recommended:

- top-right warehouse switcher in the session bar
- subtle breadcrumb or context tag on admin pages
- route/query preservation when switching warehouses where possible

---

## Data Layer Recommendation

In Flutter today, screens often call `AuthPostLoginService` or feature services directly.

In Next.js, use this layering:

### Client layer

- client components call Server Actions or receive server-fetched props
- components never talk to Supabase directly

### Feature action layer

- one server file per operation
- returns typed DTOs

Example:

```ts
// src/features/admin/actions/get-admin-roles.ts
'use server'

export async function getAdminRoles(params: { warehouseId: string }) {
  // supabase call with server client
}
```

### DTO and schema layer

- normalize server response once
- validate form inputs with Zod
- keep type naming close to the existing model names

Examples:

- `WarehouseRoleSummary`
- `WarehouseUserSummary`
- `AppNotificationSummary`

This helps migration because your team already understands these concepts.

---

## Recommended Mapping From Flutter Concepts

| Flutter | Next.js Recommendation |
|---|---|
| `AppSessionController` | Zustand session store |
| `AppSessionScope` | store hook + provider bootstrap |
| `go_router` | Next.js App Router |
| `DashboardShellScaffold` | protected app layout + shell components |
| `get_it` | plain module imports + server action layer |
| `FutureBuilder` | Server Component async route data |
| `showModalBottomSheet` | Dialog / Drawer / Sheet component |
| `TextEditingController` | React Hook Form / controlled input |
| feature service classes | feature server actions |

---

## Admin Migration Phases

## Phase 1: Foundation

- bootstrap Next.js app
- set up Supabase auth
- create session store
- create shell layout
- implement warehouse selection
- implement route guards

Deliverable:

- signed-in admin shell with warehouse-aware navigation

## Phase 2: Admin Users

- users list page
- search and filters
- invite user dialog
- warehouse membership display

Deliverable:

- `/admin/users`

## Phase 3: Admin Roles

- role list page
- create role dialog
- role detail page
- menu access management

Deliverable:

- `/admin/roles`
- `/admin/roles/[roleId]`

## Phase 4: Shared refinement

- notifications
- profile menu
- warehouse switching polish
- consistent table/filter primitives

Deliverable:

- mature reusable admin framework for later modules

---

## Suggested State Boundaries Per Admin Feature

## Admin Users

### Zustand

- selected warehouse
- allowed routes

### Server Components / Server Actions

- users list
- invitable users
- available roles

### Local state

- search string
- open invite dialog
- selected row

## Admin Roles

### Zustand

- selected warehouse
- allowed routes

### Server Components / Server Actions

- roles list
- role detail
- menu access
- assignments

### Local state

- search term
- active detail tab
- create role modal state

---

## Suggested Next.js Admin Component Inventory

Build these once and reuse:

- `PageHeader`
- `PageToolbar`
- `SearchInput`
- `DataTable`
- `EmptyState`
- `ErrorState`
- `StatusBadge`
- `RoleBadge`
- `WarehouseBadge`
- `AdminDialog`
- `ConfirmationDialog`
- `SectionTabs`
- `PermissionMatrix`

This is a good place to preserve the visual identity of the current app while making it web-native.

---

## Architecture Rules To Follow

These rules will keep the migration healthy:

1. Do not put fetched lists into Zustand.
2. Do not call Supabase directly from client components.
3. Do not make warehouse selection implicit.
4. Do not copy Flutter screen state patterns into React.
5. Keep role/user DTO names close to the current backend concepts.
6. Keep Server Actions small and feature-scoped.
7. Keep shell layout separate from feature pages.

---

## Suggested Initial File Set

If you want to start immediately, these are the first files I would create in the Next.js app:

```text
src/app/(protected)/layout.tsx
src/app/(protected)/warehouse-selection/page.tsx
src/app/(protected)/admin/layout.tsx
src/app/(protected)/admin/users/page.tsx
src/app/(protected)/admin/roles/page.tsx
src/app/(protected)/admin/roles/[roleId]/page.tsx

src/features/session/store/session-store.ts
src/features/session/hooks/use-session.ts
src/features/session/lib/route-permissions.ts

src/features/shell/components/app-shell.tsx
src/features/shell/components/app-sidebar.tsx
src/features/shell/components/app-topbar.tsx
src/features/shell/components/session-action-bar.tsx

src/features/admin/actions/get-admin-users.ts
src/features/admin/actions/get-admin-roles.ts
src/features/admin/actions/invite-user.ts
src/features/admin/actions/create-role.ts
```

---

## Recommendation Summary

If the migration is focused on admin first, the best strategy is:

- Keep feature-first architecture
- Rebuild the shell as shared web layout primitives
- Use Zustand only for session/app context
- Use Server Components for initial admin data
- Use Server Actions for admin mutations and secure data access
- Treat warehouse selection as a first-class app boundary
- Move users and roles first

This will give you a strong web foundation without forcing a full-system rewrite on day one.

---

## Proposed Next Step

The next best artifact after this document would be one of these:

1. A `Next.js folder scaffold` for the admin app
2. A `state management spec` with concrete Zustand + Server Action examples
3. A `UI wireframe spec` for admin users and roles pages
4. A `component inventory MD` for the design system

If you want, I can generate any of those next directly into `docs/`.
