-- Run after supabase-setup.sql. Safe to run again.
begin;
create table if not exists forma_private.checkouts (
  transaction_id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
create table if not exists forma_private.subscriptions (
  subscription_id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  customer_id text not null,
  status text not null,
  valid_until timestamptz,
  provider_updated_at timestamptz not null
);
revoke all on forma_private.checkouts, forma_private.subscriptions from public, anon, authenticated;
grant usage on schema forma_private to service_role;
grant all on forma_private.checkouts, forma_private.subscriptions to service_role;

create or replace function public.forma_access()
returns boolean language sql stable security definer set search_path = '' as $$
  select auth.uid() is not null and (
    exists (select 1 from forma_private.site_owner where user_id = auth.uid()) or
    exists (select 1 from forma_private.subscriptions where user_id = auth.uid()
      and status = 'active' and valid_until > now())
  );
$$;
revoke all on function public.forma_access() from public, anon, authenticated;
grant execute on function public.forma_access() to authenticated;

-- Service-only functions keep billing records inaccessible to browser clients.
create or replace function public.forma_checkout_record(p_transaction text, p_user uuid)
returns void language sql security definer set search_path = '' as $$
  insert into forma_private.checkouts(transaction_id,user_id) values(p_transaction,p_user)
  on conflict (transaction_id) do nothing;
$$;
create or replace function public.forma_billing_lookup(p_transaction text, p_subscription text, p_user uuid)
returns jsonb language sql stable security definer set search_path = '' as $$
  select case when p_transaction is not null then
    (select jsonb_build_object('user_id',user_id) from forma_private.checkouts where transaction_id=p_transaction)
  when p_subscription is not null then
    (select jsonb_build_object('user_id',user_id,'customer_id',customer_id,'subscription_id',subscription_id)
      from forma_private.subscriptions where subscription_id=p_subscription)
  else
    (select jsonb_build_object('user_id',user_id,'customer_id',customer_id,'subscription_id',subscription_id,'status',status)
      from forma_private.subscriptions where user_id=p_user
      order by (status in ('active','past_due','paused')) desc, provider_updated_at desc limit 1)
  end;
$$;
create or replace function public.forma_apply_subscription(p_id text,p_user uuid,p_customer text,
  p_status text,p_until timestamptz,p_updated timestamptz)
returns void language sql security definer set search_path = '' as $$
  insert into forma_private.subscriptions as s(subscription_id,user_id,customer_id,status,valid_until,provider_updated_at)
  values(p_id,p_user,p_customer,p_status,p_until,p_updated)
  on conflict(subscription_id) do update set status=excluded.status,valid_until=excluded.valid_until,
    provider_updated_at=excluded.provider_updated_at
  where s.user_id=excluded.user_id and s.provider_updated_at <= excluded.provider_updated_at;
$$;
revoke all on function public.forma_checkout_record(text,uuid),
  public.forma_billing_lookup(text,text,uuid),
  public.forma_apply_subscription(text,uuid,text,text,timestamptz,timestamptz) from public, anon, authenticated;
grant execute on function public.forma_checkout_record(text,uuid),
  public.forma_billing_lookup(text,text,uuid),
  public.forma_apply_subscription(text,uuid,text,text,timestamptz,timestamptz) to service_role;

create table if not exists public.forma_images (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  image text not null,
  bytes integer not null,
  created_at timestamptz not null default now()
);
create index if not exists forma_images_user on public.forma_images(user_id);
alter table public.forma_images enable row level security;
revoke all on public.forma_images from public, anon, authenticated;
grant select on public.forma_images to anon, authenticated;
grant insert (user_id,image) on public.forma_images to authenticated;

create or replace function public.forma_image_public(p_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.forma_public_portfolio
    where document->'projects' @> jsonb_build_array(jsonb_build_object('imageId',p_id::text)));
$$;
revoke all on function public.forma_image_public(uuid) from public;
grant execute on function public.forma_image_public(uuid) to anon, authenticated;
drop policy if exists forma_image_read on public.forma_images;
create policy forma_image_read on public.forma_images for select to anon, authenticated
  using ((select auth.uid()) = user_id or public.forma_image_public(id));
drop policy if exists forma_image_insert on public.forma_images;
create policy forma_image_insert on public.forma_images for insert to authenticated
  with check ((select auth.uid()) = user_id and public.forma_access());

create or replace function forma_private.check_image_quota()
returns trigger language plpgsql security definer set search_path = '' as $$
declare raw bytea; mime text; used bigint;
begin
  if auth.uid() is null or new.user_id <> auth.uid() or not public.forma_access() then
    raise exception 'Subscription required' using errcode='42501';
  end if;
  if length(new.image) > 5600000 or new.image !~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/]+={0,2}$' then
    raise exception 'Invalid image';
  end if;
  mime := split_part(split_part(new.image, ';', 1), '/', 2);
  raw := decode(split_part(new.image, ',', 2),'base64');
  if not ((mime='jpeg' and substring(raw from 1 for 3)=decode('ffd8ff','hex'))
    or (mime='png' and substring(raw from 1 for 8)=decode('89504e470d0a1a0a','hex'))
    or (mime='webp' and substring(raw from 1 for 4)=decode('52494646','hex')
      and substring(raw from 9 for 4)=decode('57454250','hex'))) then
    raise exception 'Invalid image format';
  end if;
  new.bytes := octet_length(raw);
  if new.bytes > 4194304 then raise exception 'Image exceeds 4 MiB'; end if;
  perform pg_advisory_xact_lock(hashtextextended(new.user_id::text,0));
  select coalesce(sum(bytes),0) into used from public.forma_images where user_id=new.user_id;
  if used + new.bytes > 104857600 then raise exception '100 MiB quota exceeded'; end if;
  return new;
end;
$$;
revoke all on function forma_private.check_image_quota() from public, anon, authenticated;
drop trigger if exists forma_image_quota on public.forma_images;
create trigger forma_image_quota before insert on public.forma_images
  for each row execute function forma_private.check_image_quota();

-- New documents reference owned images. Legacy inline images can be migrated by the client.
create or replace function public.forma_valid_document(doc jsonb, who uuid)
returns boolean language plpgsql stable security definer set search_path = '' as $$
declare p jsonb; image_id text;
begin
  if jsonb_typeof(doc->'projects') is distinct from 'array'
    or jsonb_typeof(doc->'settings') is distinct from 'object'
    or octet_length(doc::text)>131072 or jsonb_array_length(doc->'projects')>24 then return false; end if;
  for p in select value from jsonb_array_elements(doc->'projects') loop
    if coalesce(p->>'image','') <> '' then return false; end if;
    image_id := nullif(p->>'imageId','');
    if image_id is not null then
      if image_id !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then return false; end if;
      if not exists(select 1 from public.forma_images where id=image_id::uuid and user_id=who) then return false; end if;
    end if;
  end loop;
  return true;
end;
$$;
revoke all on function public.forma_valid_document(jsonb,uuid) from public, anon, authenticated;
grant execute on function public.forma_valid_document(jsonb,uuid) to authenticated;
drop policy if exists forma_paid_insert on public.forma_workspaces;
create policy forma_paid_insert on public.forma_workspaces as restrictive for insert to authenticated
  with check (public.forma_access() and public.forma_valid_document(document,user_id));
drop policy if exists forma_paid_update on public.forma_workspaces;
create policy forma_paid_update on public.forma_workspaces as restrictive for update to authenticated
  using (public.forma_access()) with check (public.forma_access() and public.forma_valid_document(document,user_id));
drop policy if exists forma_paid_delete on public.forma_workspaces;
create policy forma_paid_delete on public.forma_workspaces as restrictive for delete to authenticated
  using (public.forma_access());

create or replace function forma_private.lock_workspace()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(hashtextextended(new.user_id::text,0));
  return new;
end;
$$;
revoke all on function forma_private.lock_workspace() from public, anon, authenticated;
drop trigger if exists forma_workspace_lock on public.forma_workspaces;
create trigger forma_workspace_lock before insert or update on public.forma_workspaces
  for each row execute function forma_private.lock_workspace();

create or replace function public.forma_storage()
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('used',coalesce(sum(bytes),0),'limit',104857600)
  from public.forma_images where user_id=auth.uid();
$$;
revoke all on function public.forma_storage() from public, anon, authenticated;
grant execute on function public.forma_storage() to authenticated;

-- Only remove an owned image after it is no longer used in a workspace or public snapshot.
create or replace function public.forma_remove_image(p_id uuid)
returns boolean language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then return false; end if;
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text,0));
  if exists(select 1 from public.forma_workspaces where user_id=auth.uid()
    and document->'projects' @> jsonb_build_array(jsonb_build_object('imageId',p_id::text)))
    or public.forma_image_public(p_id) then return false; end if;
  delete from public.forma_images where id=p_id and user_id=auth.uid();
  return found;
end;
$$;
revoke all on function public.forma_remove_image(uuid) from public, anon, authenticated;
grant execute on function public.forma_remove_image(uuid) to authenticated;

create or replace function public.forma_clean_images()
returns integer language plpgsql security definer set search_path = '' as $$
declare item uuid; removed integer := 0;
begin
  if auth.uid() is null then return 0; end if;
  for item in select id from public.forma_images
    where user_id=auth.uid() and created_at < now() - interval '24 hours' loop
    if public.forma_remove_image(item) then removed := removed + 1; end if;
  end loop;
  return removed;
end;
$$;
revoke all on function public.forma_clean_images() from public, anon, authenticated;
grant execute on function public.forma_clean_images() to authenticated;

-- Serialize publication with workspace changes and image deletion.
create or replace function public.publish_forma_portfolio()
returns void language plpgsql security definer set search_path = '' as $$
declare caller uuid := auth.uid(); snapshot jsonb;
begin
  if caller is null or not exists(select 1 from forma_private.site_owner where user_id=caller) then
    raise exception 'Only the site owner can publish' using errcode='42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(caller::text,0));
  select document into snapshot from public.forma_workspaces where user_id=caller;
  if snapshot is null then raise exception 'Save a workspace before publishing' using errcode='22023'; end if;
  insert into public.forma_public_portfolio(id,document,published_at) values(true,snapshot,now())
  on conflict(id) do update set document=excluded.document,published_at=excluded.published_at;
end;
$$;
revoke all on function public.publish_forma_portfolio() from public, anon, authenticated;
grant execute on function public.publish_forma_portfolio() to authenticated;
commit;
