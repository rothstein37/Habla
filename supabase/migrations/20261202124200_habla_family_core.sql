begin;
create schema if not exists habla_private;
revoke all on schema habla_private from public, anon, authenticated;
create table public.habla_members (
 user_id uuid primary key references auth.users(id) on delete cascade,
 display_name text not null check (char_length(trim(display_name)) between 1 and 35 and display_name=trim(display_name)),
 member_role text not null default 'learner' check(member_role in ('admin','learner')),
 enabled boolean not null default true,
 initial_level text not null default 'A2' check(initial_level in ('A0','A1','A2','B1','B2')),
 created_at timestamptz not null default now()
);
create unique index habla_members_name_key on public.habla_members(lower(trim(display_name)));
alter table public.habla_members enable row level security;
revoke all on public.habla_members from public, anon, authenticated;
grant select on public.habla_members to authenticated;
create policy habla_own_member on public.habla_members for select to authenticated
 using(user_id=(select auth.uid()) and enabled);
create table public.habla_learning_events (
 user_id uuid not null references public.habla_members(user_id) on delete cascade,
 event_id text not null check(char_length(event_id) between 1 and 120),
 event_type text not null check(event_type in ('attempt','session','study_segment','pack_approval','level_change','enrichment_change')),
 occurred_at timestamptz not null,
 received_at timestamptz not null default now(),
 payload jsonb not null check(jsonb_typeof(payload)='object' and octet_length(payload::text)<=32768),
 primary key(user_id,event_id),
 check(event_type<>'attempt' or (jsonb_typeof(payload->'points')='number' and (payload->>'points') ~ '^(10|[0-9])$') is true)
);
alter table public.habla_learning_events enable row level security;
revoke all on public.habla_learning_events from public,anon,authenticated;
grant select on public.habla_learning_events to authenticated;
grant insert(user_id,event_id,event_type,occurred_at,payload) on public.habla_learning_events to authenticated;
create policy habla_own_events_read on public.habla_learning_events for select to authenticated
 using(user_id=(select auth.uid()) and exists(select 1 from public.habla_members m where m.user_id=(select auth.uid()) and m.enabled));
create policy habla_own_events_insert on public.habla_learning_events for insert to authenticated
 with check(user_id=(select auth.uid()) and occurred_at<=now()+interval '10 minutes' and exists(select 1 from public.habla_members m where m.user_id=(select auth.uid()) and m.enabled));
create index habla_events_user_time on public.habla_learning_events(user_id,occurred_at);
-- The public aggregate table has no private attempt text, email or mastery values.
-- Its rows are maintained exclusively by a private trigger.
create table public.habla_scores (
 user_id uuid primary key references public.habla_members(user_id) on delete cascade,
 display_name text not null,
 enabled boolean not null,
 total_points bigint not null default 0 check(total_points>=0)
);
create table public.habla_weekly_scores (
 user_id uuid not null references public.habla_members(user_id) on delete cascade,
 week_start date not null,
 points bigint not null default 0 check(points>=0),
 primary key(user_id,week_start)
);
alter table public.habla_scores enable row level security;
alter table public.habla_weekly_scores enable row level security;
revoke all on public.habla_scores,public.habla_weekly_scores from public,anon,authenticated;
grant select on public.habla_scores,public.habla_weekly_scores to authenticated;
create policy habla_family_scores on public.habla_scores for select to authenticated
 using(enabled and exists(select 1 from public.habla_members m where m.user_id=(select auth.uid()) and m.enabled));
create policy habla_family_weekly on public.habla_weekly_scores for select to authenticated
 using(week_start=date_trunc('week',now() at time zone 'Asia/Jerusalem')::date and exists(select 1 from public.habla_scores s where s.user_id=habla_weekly_scores.user_id and s.enabled));
create function habla_private.member_score_row() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.habla_scores(user_id,display_name,enabled)
 values(new.user_id,new.display_name,new.enabled)
 on conflict(user_id) do update set display_name=excluded.display_name,enabled=excluded.enabled;
 return new;
end; $$;
revoke all on function habla_private.member_score_row() from public,anon,authenticated;
create trigger habla_member_score_row after insert or update of display_name,enabled on public.habla_members for each row execute function habla_private.member_score_row();
create function habla_private.record_score() returns trigger language plpgsql security definer set search_path='' as $$
declare v_points integer; v_week date;
begin
 if new.event_type='attempt' then
  v_points=(new.payload->>'points')::integer;
  v_week=date_trunc('week',new.occurred_at at time zone 'Asia/Jerusalem')::date;
  update public.habla_scores set total_points=total_points+v_points where user_id=new.user_id;
  insert into public.habla_weekly_scores(user_id,week_start,points) values(new.user_id,v_week,v_points)
  on conflict(user_id,week_start) do update set points=public.habla_weekly_scores.points+excluded.points;
 end if;
 return new;
end; $$;
revoke all on function habla_private.record_score() from public,anon,authenticated;
create trigger habla_record_score after insert on public.habla_learning_events for each row execute function habla_private.record_score();
create view public.habla_leaderboard with (security_invoker=true) as
 select s.display_name,s.total_points,coalesce(w.points,0)::bigint as weekly_points
 from public.habla_scores s left join public.habla_weekly_scores w
 on w.user_id=s.user_id and w.week_start=date_trunc('week',now() at time zone 'Asia/Jerusalem')::date
 where s.enabled;
revoke all on public.habla_leaderboard from public,anon,authenticated;
grant select on public.habla_leaderboard to authenticated;
create table habla_private.word_mastery (
 user_id uuid not null references public.habla_members(user_id) on delete cascade,
 word_key text not null,
 stage integer not null check(stage between 0 and 5),
 review_after timestamptz not null,
 last_event_id text,
 primary key(user_id,word_key)
);
alter table habla_private.word_mastery enable row level security;
revoke all on habla_private.word_mastery from public,anon,authenticated;
commit;