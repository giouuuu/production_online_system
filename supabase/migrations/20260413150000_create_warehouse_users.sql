create table if not exists public."WarehouseUsers" (
  id uuid primary key default gen_random_uuid(),
  warehouse_id uuid not null references public."Warehouses"(id) on delete cascade,
  user_id uuid not null references public."Users"(id) on delete cascade,
  status text not null default 'active',
  invited_by uuid null references public."Users"(id) on delete set null,
  joined_at timestamp with time zone null default now(),
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  unique (warehouse_id, user_id),
  constraint warehouse_users_status_check check (
    status in ('invited', 'active', 'inactive')
  )
);

create index if not exists warehouse_users_warehouse_id_idx
on public."WarehouseUsers" (warehouse_id, status, created_at desc);

create or replace function public.set_warehouse_users_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists set_warehouse_users_updated_at on public."WarehouseUsers";

create trigger set_warehouse_users_updated_at
before update on public."WarehouseUsers"
for each row
execute function public.set_warehouse_users_updated_at();

alter table public."WarehouseUsers" enable row level security;

create policy "Authenticated users can view warehouse users"
on public."WarehouseUsers"
for select
to authenticated
using (true);

create policy "Authenticated users can create warehouse users"
on public."WarehouseUsers"
for insert
to authenticated
with check (true);

create policy "Authenticated users can update warehouse users"
on public."WarehouseUsers"
for update
to authenticated
using (true)
with check (true);

insert into public."WarehouseUsers" (
  warehouse_id,
  user_id,
  status,
  invited_by,
  joined_at
)
select distinct
  wr.warehouse_id,
  uwr.user_id,
  case when uwr.is_active then 'active' else 'inactive' end,
  uwr.assigned_by,
  coalesce(uwr.assigned_at, now())
from public."UserWarehouseRoles" uwr
join public."WarehouseRoles" wr
  on wr.id = uwr.warehouse_role_id
on conflict (warehouse_id, user_id) do update
set
  status = excluded.status,
  invited_by = excluded.invited_by;
