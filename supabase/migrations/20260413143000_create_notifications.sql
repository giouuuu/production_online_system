create table if not exists public."Notifications" (
  id uuid primary key default gen_random_uuid(),
  recipient_user_id uuid not null references public."Users"(id) on delete cascade,
  sender_user_id uuid null references public."Users"(id) on delete set null,
  warehouse_id uuid null references public."Warehouses"(id) on delete cascade,
  warehouse_role_id uuid null references public."WarehouseRoles"(id) on delete set null,
  notification_type text not null,
  title text not null,
  message text not null,
  status text not null default 'unread',
  action_type text null,
  action_payload jsonb not null default '{}'::jsonb,
  read_at timestamp with time zone null,
  responded_at timestamp with time zone null,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  constraint notifications_type_check check (
    notification_type in (
      'warehouse_invite',
      'warehouse_role_assigned',
      'system'
    )
  ),
  constraint notifications_status_check check (
    status in (
      'unread',
      'read',
      'accepted',
      'declined'
    )
  )
);

create index if not exists notifications_recipient_user_id_idx
on public."Notifications" (recipient_user_id, status, created_at desc);

create index if not exists notifications_warehouse_id_idx
on public."Notifications" (warehouse_id);

create or replace function public.set_notifications_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists set_notifications_updated_at on public."Notifications";

create trigger set_notifications_updated_at
before update on public."Notifications"
for each row
execute function public.set_notifications_updated_at();

alter table public."Notifications" enable row level security;

create policy "Users can view own notifications"
on public."Notifications"
for select
to authenticated
using (
  exists (
    select 1
    from public."Users" u
    where u.id = recipient_user_id
      and u.auth_id = auth.uid()
  )
);

create policy "Users can create notifications they send"
on public."Notifications"
for insert
to authenticated
with check (
  sender_user_id is null
  or exists (
    select 1
    from public."Users" u
    where u.id = sender_user_id
      and u.auth_id = auth.uid()
  )
);

create policy "Recipients can update own notifications"
on public."Notifications"
for update
to authenticated
using (
  exists (
    select 1
    from public."Users" u
    where u.id = recipient_user_id
      and u.auth_id = auth.uid()
  )
)
with check (
  exists (
    select 1
    from public."Users" u
    where u.id = recipient_user_id
      and u.auth_id = auth.uid()
  )
);
