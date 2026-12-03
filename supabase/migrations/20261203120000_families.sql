-- Families: the grown-ups who share a set of children.
--
-- Children belong to a family, not to one grown-up, so any number of parents (or grandparents)
-- can sign in and see the same children, lists and progress. Each grown-up is in one family at a
-- time. Children never sign in: a grown-up signs in once on a device and the children appear.
--
-- The app keeps working offline from its own copy on the device. Each child is one row holding
-- the child's record as JSON, with a version number the app uses to spot and merge changes made
-- on two devices at once.

create table public.families (
  id uuid primary key default gen_random_uuid(),
  name text not null default 'My family' check (char_length(name) <= 60),
  created_at timestamptz not null default now()
);

create table public.family_members (
  family_id uuid not null references public.families (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  email text,
  joined_at timestamptz not null default now(),
  primary key (family_id, user_id),
  unique (user_id)
);

create table public.family_invites (
  code text primary key,
  family_id uuid not null references public.families (id) on delete cascade,
  created_by uuid references auth.users (id) on delete set null,
  expires_at timestamptz not null default now() + interval '7 days'
);
create index family_invites_family_idx on public.family_invites (family_id);

create table public.kids (
  family_id uuid not null references public.families (id) on delete cascade,
  id text not null check (char_length(id) <= 40),
  data jsonb not null check (pg_column_size(data) < 2000000),
  version integer not null default 1,
  deleted boolean not null default false,
  updated_at timestamptz not null default now(),
  updated_by uuid default auth.uid() references auth.users (id) on delete set null,
  primary key (family_id, id)
);

create function public.touch_kid() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  new.updated_by := auth.uid();
  return new;
end $$;
create trigger kids_touch before update on public.kids
  for each row execute function public.touch_kid();

-- The signed-in grown-up's family, used by the access rules below.
create function public.my_family() returns uuid
language sql stable security definer set search_path = '' as $$
  select family_id from public.family_members where user_id = auth.uid()
$$;

/* ---------- access rules ---------- */
alter table public.families enable row level security;
alter table public.family_members enable row level security;
alter table public.family_invites enable row level security;
alter table public.kids enable row level security;

create policy "Members see their family" on public.families
  for select to authenticated using (id = public.my_family());
create policy "Members rename their family" on public.families
  for update to authenticated using (id = public.my_family()) with check (id = public.my_family());

create policy "Members see each other" on public.family_members
  for select to authenticated using (family_id = public.my_family());

-- Invites are only reached through create_invite and join_family.

create policy "Members see the children" on public.kids
  for select to authenticated using (family_id = public.my_family());
create policy "Members add children" on public.kids
  for insert to authenticated with check (family_id = public.my_family());
create policy "Members update children" on public.kids
  for update to authenticated using (family_id = public.my_family()) with check (family_id = public.my_family());
-- No delete: a deleted child is marked deleted so every device hears about it.

revoke all on public.families, public.family_members, public.family_invites, public.kids from anon, authenticated;
grant select on public.families to authenticated;
grant update (name) on public.families to authenticated;
grant select on public.family_members to authenticated;
grant select, insert on public.kids to authenticated;
grant update (data, version, deleted) on public.kids to authenticated;

/* ---------- family actions ---------- */

-- Puts the signed-in grown-up in a family of their own if they aren't in one yet.
create function public.ensure_family() returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  fam uuid;
begin
  if uid is null then raise exception 'Not signed in'; end if;
  select family_id into fam from public.family_members where user_id = uid;
  if fam is not null then return fam; end if;
  insert into public.families default values returning id into fam;
  insert into public.family_members (family_id, user_id, email)
    values (fam, uid, (select email from auth.users where id = uid));
  return fam;
end $$;

-- An invite code another grown-up can use to join. Reuses a live code rather than making a new
-- one each time, and lasts a week.
create function public.create_invite() returns text
language plpgsql security definer set search_path = '' as $$
declare
  fam uuid := public.my_family();
  c text;
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
begin
  if fam is null then raise exception 'Not in a family'; end if;
  delete from public.family_invites where expires_at < now();
  select code into c from public.family_invites
    where family_id = fam and expires_at > now() + interval '1 day'
    order by expires_at desc limit 1;
  if c is not null then return c; end if;
  loop
    c := '';
    for i in 1..8 loop
      c := c || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
    end loop;
    begin
      insert into public.family_invites (code, family_id, created_by) values (c, fam, auth.uid());
      return c;
    exception when unique_violation then
      -- try another code
    end;
  end loop;
end $$;

-- Joins the family an invite code belongs to. A grown-up is in one family at a time, so this
-- leaves their old one; an old family nobody is left in is deleted (the app offers to bring the
-- children on this device across first).
create function public.join_family(invite text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  fam uuid;
  old uuid;
begin
  if uid is null then raise exception 'Not signed in'; end if;
  select family_id into fam from public.family_invites
    where code = upper(regexp_replace(invite, '[^A-Za-z0-9]', '', 'g')) and expires_at > now();
  if fam is null then raise exception 'INVITE_NOT_FOUND'; end if;
  select family_id into old from public.family_members where user_id = uid;
  if old = fam then return fam; end if;
  if old is not null then
    delete from public.family_members where user_id = uid;
    delete from public.families f where f.id = old
      and not exists (select 1 from public.family_members m where m.family_id = old);
  end if;
  insert into public.family_members (family_id, user_id, email)
    values (fam, uid, (select email from auth.users where id = uid));
  return fam;
end $$;

-- Takes another grown-up out of the family. To leave yourself, sign out (or join another family).
create function public.remove_member(member uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  fam uuid := public.my_family();
begin
  if fam is null then raise exception 'Not in a family'; end if;
  if member = auth.uid() then raise exception 'Use sign out to leave'; end if;
  delete from public.family_members where family_id = fam and user_id = member;
end $$;

revoke all on function public.my_family(), public.ensure_family(), public.create_invite(),
  public.join_family(text), public.remove_member(uuid), public.touch_kid() from public, anon;
grant execute on function public.my_family(), public.ensure_family(), public.create_invite(),
  public.join_family(text), public.remove_member(uuid) to authenticated;

-- Live updates: a list added on one phone turns up on the child's tablet straight away.
alter publication supabase_realtime add table public.kids;
