create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (btrim(display_name) <> '')
);

create or replace function public.create_profile_for_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(
      nullif(btrim(new.raw_user_meta_data ->> 'display_name'), ''),
      nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
      'Dinner Bell member'
    )
  );
  return new;
end;
$$;

revoke all on function public.create_profile_for_auth_user() from public;

create trigger on_auth_user_created_create_profile
  after insert on auth.users
  for each row execute function public.create_profile_for_auth_user();

insert into public.profiles (id, display_name)
select
  id,
  coalesce(
    nullif(btrim(raw_user_meta_data ->> 'display_name'), ''),
    nullif(split_part(coalesce(email, ''), '@', 1), ''),
    'Dinner Bell member'
  )
from auth.users
on conflict (id) do nothing;

create table public.dinner_entries (
  dinner_date date primary key,
  cook_user_id uuid not null references public.profiles(id) on delete restrict,
  dinner_name text check (dinner_name is null or btrim(dinner_name) <> '')
);

alter table public.profiles enable row level security;
alter table public.dinner_entries enable row level security;

revoke all on public.profiles, public.dinner_entries from anon, authenticated;
grant select on public.profiles to authenticated;
grant select, insert, update, delete on public.dinner_entries to authenticated;

create policy "Authenticated users can view profiles"
  on public.profiles for select to authenticated
  using (true);

create policy "Authenticated users can view dinner entries"
  on public.dinner_entries for select to authenticated
  using (true);

create policy "Authenticated users can add dinner entries"
  on public.dinner_entries for insert to authenticated
  with check (true);

create policy "Authenticated users can update dinner entries"
  on public.dinner_entries for update to authenticated
  using (true)
  with check (true);

create policy "Authenticated users can delete dinner entries"
  on public.dinner_entries for delete to authenticated
  using (true);
