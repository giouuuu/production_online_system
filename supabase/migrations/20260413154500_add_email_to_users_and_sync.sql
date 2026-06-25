alter table public."Users"
  add column if not exists email text;

update public."Users" u
set email = au.email
from auth.users au
where au.id = u.auth_id
  and (u.email is distinct from au.email);

create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public."Users" (auth_id, email)
  values (new.id, new.email)
  on conflict (auth_id) do update
  set email = excluded.email;

  return new;
end;
$$;

create or replace function public.handle_auth_user_email_updated()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update public."Users"
  set email = new.email
  where auth_id = new.id;

  return new;
end;
$$;

drop trigger if exists on_auth_user_email_updated on auth.users;

create trigger on_auth_user_email_updated
after update of email on auth.users
for each row
execute function public.handle_auth_user_email_updated();
