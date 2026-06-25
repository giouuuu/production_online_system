create policy "Authenticated users can view user directory"
on public."Users"
for select
to authenticated
using (true);
