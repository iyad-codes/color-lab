-- Run once in the Supabase SQL Editor as the project administrator.
-- This script never assigns ownership based on an email or the first signup.
begin;

create schema if not exists forma_private;
revoke all on schema forma_private from public, anon, authenticated;

create table if not exists forma_private.site_owner (
  id boolean primary key default true check (id),
  user_id uuid not null unique references auth.users(id) on delete cascade
);
revoke all on forma_private.site_owner from public, anon, authenticated;

create table if not exists public.forma_workspaces (
  user_id uuid primary key references auth.users(id) on delete cascade,
  document jsonb not null,
  constraint forma_workspace_document check (
    case when jsonb_typeof(document->'projects') = 'array'
      and jsonb_typeof(document->'settings') = 'object'
    then jsonb_array_length(document->'projects') <= 24
      and octet_length(document::text) <= 8388608
    else false end
  )
);
alter table public.forma_workspaces enable row level security;
revoke all on public.forma_workspaces from public, anon, authenticated;
grant select, insert, update, delete on public.forma_workspaces to authenticated;

drop policy if exists forma_workspace_read on public.forma_workspaces;
create policy forma_workspace_read on public.forma_workspaces
  for select to authenticated using ((select auth.uid()) = user_id);
drop policy if exists forma_workspace_insert on public.forma_workspaces;
create policy forma_workspace_insert on public.forma_workspaces
  for insert to authenticated with check ((select auth.uid()) = user_id);
drop policy if exists forma_workspace_update on public.forma_workspaces;
create policy forma_workspace_update on public.forma_workspaces
  for update to authenticated using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
drop policy if exists forma_workspace_delete on public.forma_workspaces;
create policy forma_workspace_delete on public.forma_workspaces
  for delete to authenticated using ((select auth.uid()) = user_id);

create table if not exists public.forma_public_portfolio (
  id boolean primary key default true check (id),
  document jsonb not null,
  published_at timestamptz not null default now()
);
alter table public.forma_public_portfolio enable row level security;
revoke all on public.forma_public_portfolio from public, anon, authenticated;
grant select on public.forma_public_portfolio to anon, authenticated;
drop policy if exists forma_public_read on public.forma_public_portfolio;
create policy forma_public_read on public.forma_public_portfolio
  for select to anon, authenticated using (true);

create or replace function public.is_forma_owner()
returns boolean language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from forma_private.site_owner
    where user_id = (select auth.uid())
  );
$$;
revoke all on function public.is_forma_owner() from public, anon, authenticated;
grant execute on function public.is_forma_owner() to authenticated;

create or replace function public.publish_forma_portfolio()
returns void language plpgsql security definer
set search_path = ''
as $$
declare
  caller uuid := auth.uid();
  snapshot jsonb;
begin
  if caller is null or not exists (
    select 1 from forma_private.site_owner where user_id = caller
  ) then
    raise exception 'Only the site owner can publish' using errcode = '42501';
  end if;
  select document into snapshot from public.forma_workspaces where user_id = caller;
  if snapshot is null then
    raise exception 'Save a workspace before publishing' using errcode = '22023';
  end if;
  insert into public.forma_public_portfolio (id, document, published_at)
  values (true, snapshot, now())
  on conflict (id) do update
    set document = excluded.document, published_at = excluded.published_at;
end;
$$;
revoke all on function public.publish_forma_portfolio() from public, anon, authenticated;
grant execute on function public.publish_forma_portfolio() to authenticated;

commit;

-- After the owner signs in, assign their Auth user UUID in the SQL Editor.
-- Replace the example UUID with the owner's actual UUID from Authentication > Users.
-- insert into forma_private.site_owner (id, user_id)
-- values (true, '00000000-0000-0000-0000-000000000000')
-- on conflict (id) do update set user_id = excluded.user_id;
