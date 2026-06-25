alter table public."Users"
  alter column first_name drop not null,
  alter column last_name drop not null,
  alter column date_of_employment drop not null;

alter table public."Users"
  add constraint users_auth_id_key unique (auth_id);

create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public."Users" (auth_id)
  values (new.id)
  on conflict (auth_id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;

create trigger on_auth_user_created
after insert on auth.users
for each row
execute function public.handle_new_auth_user();
