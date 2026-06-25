create table if not exists public."WarehouseRoleMenuAccess" (
  id uuid primary key default gen_random_uuid(),
  warehouse_role_id uuid not null references public."WarehouseRoles"(id) on delete cascade,
  route_location text not null,
  can_access boolean not null default true,
  created_at timestamp with time zone not null default now(),
  created_by uuid null default auth.uid() references auth.users(id),
  unique (warehouse_role_id, route_location)
);

alter table public."WarehouseRoleMenuAccess" enable row level security;

create policy "Authenticated users can view warehouse role menu access"
on public."WarehouseRoleMenuAccess"
for select
to authenticated
using (true);

create policy "Users can create warehouse role menu access"
on public."WarehouseRoleMenuAccess"
for insert
to authenticated
with check ((select auth.uid()) = created_by);

create policy "Users can update own warehouse role menu access"
on public."WarehouseRoleMenuAccess"
for update
to authenticated
using ((select auth.uid()) = created_by)
with check ((select auth.uid()) = created_by);

create policy "Users can delete own warehouse role menu access"
on public."WarehouseRoleMenuAccess"
for delete
to authenticated
using ((select auth.uid()) = created_by);
