begin;
-- Sunday 00:00 to the following Sunday 00:00 in Israel; retain 24-hour grace.
do $$ begin if exists(select 1 from habla_private.weekly_awards) or exists(select 1 from habla_private.weekly_closures) then raise exception 'Existing finalized weeks need separate migration review';end if;end $$;
create function habla_private.israel_week_start(t timestamptz) returns date language sql stable security invoker set search_path='' as $$ select (date_trunc('week',(t at time zone 'Asia/Jerusalem')+interval '1 day')-interval '1 day')::date $$;
revoke all on function habla_private.israel_week_start(timestamptz) from public,anon,authenticated;
create or replace function habla_private.record_score() returns trigger language plpgsql security definer set search_path='' as $$
declare v_points integer; v_week date;
begin
 if new.event_type='attempt' then
  v_points=(new.payload->>'points')::integer;
  v_week=habla_private.israel_week_start(new.occurred_at);
  update public.habla_scores set total_points=total_points+v_points where user_id=new.user_id;
  insert into public.habla_weekly_scores(user_id,week_start,points) values(new.user_id,v_week,v_points)
  on conflict(user_id,week_start) do update set points=public.habla_weekly_scores.points+excluded.points;
 end if;return new;
end $$;
-- Rebuild the unfinalized aggregates from their authoritative events, without editing attempt records.
lock table public.habla_learning_events in share row exclusive mode;
delete from public.habla_weekly_scores;
insert into public.habla_weekly_scores(user_id,week_start,points)
select user_id,habla_private.israel_week_start(occurred_at),sum((payload->>'points')::integer)
from public.habla_learning_events where event_type='attempt' group by 1,2;
alter policy habla_family_weekly on public.habla_weekly_scores using (
 week_start=(date_trunc('week',(now() at time zone 'Asia/Jerusalem')+interval '1 day')-interval '1 day')::date
 and exists(select 1 from public.habla_scores s where s.user_id=habla_weekly_scores.user_id and s.enabled));
create or replace view public.habla_leaderboard with(security_invoker=true) as
 select s.display_name,(s.total_points+s.bonus_points)::bigint as total_points,coalesce(w.points,0)::bigint as weekly_points,s.bonus_points
 from public.habla_scores s left join public.habla_weekly_scores w on w.user_id=s.user_id
 and w.week_start=(date_trunc('week',(now() at time zone 'Asia/Jerusalem')+interval '1 day')-interval '1 day')::date where s.enabled;
create or replace function habla_private.award_weekly_bonuses(as_of timestamptz default now()) returns integer
language plpgsql security invoker set search_path='' as $$
declare w date; max_score bigint; n int:=0; added int;
begin
 if not pg_catalog.pg_try_advisory_xact_lock(pg_catalog.hashtextextended('habla-weekly-bonus',0)) then return 0;end if;
 for w in select x::date from pg_catalog.generate_series(timestamp '2026-11-29',((as_of at time zone 'Asia/Jerusalem')::date-8)::timestamp,interval '7 days') x loop
  insert into habla_private.weekly_closures(week_start) values(w) on conflict do nothing;
  get diagnostics added=row_count;if added=0 then continue;end if;
  select max(s.points) into max_score from public.habla_weekly_scores s join public.habla_members m using(user_id) where s.week_start=w and m.enabled;
  if max_score is null or max_score<=0 then continue;end if;
  with awarded as (
   insert into habla_private.weekly_awards(week_start,user_id,bonus,weekly_points)
   select w,s.user_id,50,s.points from public.habla_weekly_scores s join public.habla_members m using(user_id)
   where s.week_start=w and s.points=max_score and m.enabled on conflict do nothing returning user_id,bonus
  )
  update public.habla_scores s set bonus_points=s.bonus_points+a.bonus from awarded a where s.user_id=a.user_id;
  get diagnostics added=row_count;n:=n+added;
 end loop;return n;
end $$;
-- A reset invalidates stale browser caches and old queued attempts; no credentials are changed.
alter table public.habla_members add column progress_epoch uuid,add column progress_reset_at timestamptz;
create function habla_private.check_progress_epoch() returns trigger language plpgsql security definer set search_path='' as $$
declare expected uuid; reset_at timestamptz;
begin
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.user_id::text,0));
 select m.progress_epoch,m.progress_reset_at into expected,reset_at from public.habla_members m where m.user_id=new.user_id;
 if expected is not null and (new.payload->>'progress_epoch' is distinct from expected::text or new.occurred_at<reset_at) then
  raise exception 'Habla progress reset: refresh the app before syncing' using errcode='23514';
 end if;return new;
end $$;
revoke all on function habla_private.check_progress_epoch() from public,anon,authenticated;
create trigger habla_00_progress_epoch before insert on public.habla_learning_events for each row execute function habla_private.check_progress_epoch();
commit;