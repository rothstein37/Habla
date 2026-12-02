-- Habla family backend: draft, NOT applied or tested on a live database.
-- Provision auth users through Supabase dashboard or verified admin server;
-- no client-side signup, public admin key, or role-by-display-name.
begin;
create table public.habla_members (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (char_length(trim(display_name)) between 1 and 35),
  member_role text not null default 'learner' check (member_role in ('admin','learner')),
  enabled boolean not null default true,
  initial_level text not null default 'A2' check (initial_level in ('A0','A1','A2','B1','B2')),
  created_at timestamptz not null default now()
);
create unique index habla_members_name_key on public.habla_members(lower(trim(display_name)));
alter table public.habla_members enable row level security;
revoke all on public.habla_members from public, anon, authenticated;
grant select on public.habla_members to authenticated;
create policy habla_own_member on public.habla_members for select to authenticated
  using (user_id=(select auth.uid()) and enabled);
-- Append-only events with stable IDs for idempotent sync. No user-supplied user id
-- can pass another member's policy. Clients cannot rewrite or delete history.
create table public.habla_learning_events (
  user_id uuid not null references public.habla_members(user_id) on delete cascade,
  event_id text not null check (char_length(event_id) between 1 and 120),
  event_type text not null check (event_type in ('attempt','study_segment','pack_approval','level_change')),
  occurred_at timestamptz not null,
  received_at timestamptz not null default now(),
  payload jsonb not null check (jsonb_typeof(payload)='object' and octet_length(payload::text)<=8192),
  primary key (user_id,event_id)
);
alter table public.habla_learning_events enable row level security;
revoke all on public.habla_learning_events from public, anon, authenticated;
grant select on public.habla_learning_events to authenticated;
grant insert(user_id,event_id,event_type,occurred_at,payload) on public.habla_learning_events to authenticated;
create policy habla_own_events_read on public.habla_learning_events for select to authenticated
  using (user_id=(select auth.uid()) and exists (select 1 from public.habla_members m where m.user_id=(select auth.uid()) and m.enabled));
create policy habla_own_events_insert on public.habla_learning_events for insert to authenticated
  with check (user_id=(select auth.uid()) and exists (select 1 from public.habla_members m where m.user_id=(select auth.uid()) and m.enabled));
create index habla_events_user_time on public.habla_learning_events(user_id,occurred_at);
-- The initial cloud scoreboard is a family-trust scoreboard, not anti-cheat.
-- Accept only a validated numeric field; expose aggregates rather than answers.
create function public.habla_leaderboard()
returns table(display_name text, points bigint)
language sql stable security definer set search_path='' as $$
  select m.display_name,
         coalesce(sum(case when e.event_type='attempt' and
         jsonb_typeof(e.payload->'points')='number' and
         (e.payload->>'points') ~ '^(10|[0-9])$'
         then (e.payload->>'points')::integer else 0 end),0)::bigint
  from public.habla_members m
  left join public.habla_learning_events e on e.user_id=m.user_id
  where m.enabled and exists(select 1 from public.habla_members viewer
      where viewer.user_id=auth.uid() and viewer.enabled)
  group by m.user_id,m.display_name
  order by 2 desc,1;
$$;
revoke execute on function public.habla_leaderboard() from public,anon,authenticated;
grant execute on function public.habla_leaderboard() to authenticated;
-- Only the SQL owner/service role can insert or change the server-side member
-- roster at this stage. Admin UI/server provisioning follows after live tests.
-- Store adaptive state in a NON-EXPOSED schema in the future; no browser endpoint
-- for raw word mastery. Offline state cannot be truly secret from device owner.
create schema if not exists habla_private;
revoke all on schema habla_private from public,anon,authenticated;
create table habla_private.word_mastery (
  user_id uuid not null references public.habla_members(user_id) on delete cascade,
  word_key text not null,
  stage integer not null check(stage between 0 and 5),
  review_after timestamptz not null,
  last_event_id text,
  primary key (user_id,word_key)
);
alter table habla_private.word_mastery enable row level security;
revoke all on habla_private.word_mastery from public,anon,authenticated;
commit;
