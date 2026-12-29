-- Locked tables: only the functions below can reach them, and each checks the invite code.
create table public.trip_access (id boolean primary key default true check (id), code_hash text not null);
create table public.trip_docs (
  kind text not null check (kind in ('days','spots','todos')),
  id text not null check (id ~ '^[A-Za-z0-9_-]{1,64}$'),
  data jsonb not null check (jsonb_typeof(data) = 'object' and octet_length(data::text) < 8000),
  updated_at timestamptz not null default now(),
  primary key (kind, id));
alter table public.trip_access enable row level security;
alter table public.trip_docs enable row level security;
revoke all on public.trip_access, public.trip_docs from public, anon, authenticated;

create schema if not exists trip_private;
revoke all on schema trip_private from public;
create function trip_private.check_code(code text) returns void language plpgsql security definer set search_path = '' as $$
begin
  if code is null or not exists (select 1 from public.trip_access a where a.code_hash = encode(sha256(convert_to(code,'UTF8')),'hex')) then
    raise exception 'bad invite code' using errcode = '28000';
  end if;
end $$;

create function public.trip_load(code text) returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform trip_private.check_code(code);
  return (select coalesce(jsonb_agg(jsonb_build_object('kind',d.kind,'id',d.id,'data',d.data) order by d.kind, d.id),'[]'::jsonb) from public.trip_docs d);
end $$;

create function public.trip_save(code text, doc_kind text, doc_id text, doc jsonb, is_patch boolean) returns void language plpgsql security definer set search_path = '' as $$
begin
  perform trip_private.check_code(code);
  if doc_kind = 'days' then raise exception 'days are fixed'; end if;
  if is_patch then
    update public.trip_docs d set data = d.data || doc, updated_at = now() where d.kind = doc_kind and d.id = doc_id;
    if not found then raise exception 'not found'; end if;
  else
    if (select count(*) from public.trip_docs) > 2000 then raise exception 'trip is full'; end if;
    insert into public.trip_docs(kind,id,data) values (doc_kind,doc_id,doc)
    on conflict (kind,id) do update set data = excluded.data, updated_at = now();
  end if;
end $$;

create function public.trip_delete(code text, doc_kind text, doc_id text) returns void language plpgsql security definer set search_path = '' as $$
begin
  perform trip_private.check_code(code);
  if doc_kind = 'days' then raise exception 'days are fixed'; end if;
  delete from public.trip_docs d where d.kind = doc_kind and d.id = doc_id;
end $$;

revoke all on function trip_private.check_code(text) from public;
revoke all on function public.trip_load(text), public.trip_save(text,text,text,jsonb,boolean), public.trip_delete(text,text,text) from public;
grant execute on function public.trip_load(text), public.trip_save(text,text,text,jsonb,boolean), public.trip_delete(text,text,text) to anon, authenticated;
