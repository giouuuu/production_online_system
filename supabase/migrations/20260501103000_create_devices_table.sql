create table if not exists public.devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public."Users"(id) on delete cascade,
  device_name text not null,
  platform text not null,
  android_id text null,
  verification_code text null,
  notes text null,
  approval_status text not null default 'pending',
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  constraint devices_approval_status_check check (
    approval_status in ('pending', 'approved', 'rejected')
  )
);

create index if not exists devices_user_id_created_at_idx
on public.devices (user_id, created_at desc);

create unique index if not exists devices_android_id_unique_idx
on public.devices (android_id)
where android_id is not null;

create or replace function public.set_devices_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists set_devices_updated_at on public.devices;

create trigger set_devices_updated_at
before update on public.devices
for each row
execute function public.set_devices_updated_at();

alter table public.devices enable row level security;

create policy "Users can view own devices"
on public.devices
for select
to authenticated
using (auth.uid() = user_id);

create policy "Users can create own devices"
on public.devices
for insert
to authenticated
with check (auth.uid() = user_id);

create policy "Users can update own devices"
on public.devices
for update
to authenticated
using (auth.uid() = user_id)
with check (auth.uid() = user_id);
