begin;
alter table public.habla_invites add column if not exists provision_email text;
create unique index if not exists habla_invites_provision_email_idx on public.habla_invites(provision_email) where provision_email is not null;
create index if not exists habla_invites_creator_idx on public.habla_invites(created_by);
create index if not exists habla_invites_target_idx on public.habla_invites(target_user_id);
alter table public.habla_learning_events drop constraint habla_learning_events_event_type_check;
alter table public.habla_learning_events add constraint habla_learning_events_event_type_check check(event_type in ('attempt','session','study_segment','pack_approval','level_change','enrichment_change','app_visit'));
alter table public.habla_scores add column bonus_points bigint not null default 0 check(bonus_points>=0);
create table habla_private.weekly_closures(week_start date primary key,closed_at timestamptz not null default now());
create table habla_private.weekly_awards(week_start date not null references habla_private.weekly_closures(week_start),user_id uuid not null references public.habla_members(user_id) on delete cascade,bonus integer not null check(bonus=50),weekly_points bigint not null check(weekly_points>0),primary key(week_start,user_id));
create index habla_weekly_awards_user_idx on habla_private.weekly_awards(user_id);
alter table habla_private.weekly_closures enable row level security;
alter table habla_private.weekly_awards enable row level security;
revoke all on habla_private.weekly_closures,habla_private.weekly_awards from public,anon,authenticated;
create policy habla_closures_deny on habla_private.weekly_closures for all to anon,authenticated using(false) with check(false);
create policy habla_awards_deny on habla_private.weekly_awards for all to anon,authenticated using(false) with check(false);
create function habla_private.award_weekly_bonuses(as_of timestamptz default now()) returns integer
language plpgsql security invoker set search_path='' as $$
declare w date; max_score bigint; n int:=0; added int;
begin
 if not pg_catalog.pg_try_advisory_xact_lock(pg_catalog.hashtextextended('habla-weekly-bonus',0)) then return 0;end if;
 for w in select x::date from pg_catalog.generate_series(timestamp '2026-11-30',((as_of at time zone 'Asia/Jerusalem')::date-8)::timestamp,interval '7 days') x loop
  insert into habla_private.weekly_closures(week_start) values(w) on conflict do nothing;
  get diagnostics added=row_count;
  if added=0 then continue;end if;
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
revoke all on function habla_private.award_weekly_bonuses(timestamptz) from public,anon,authenticated;
create or replace view public.habla_leaderboard with (security_invoker=true) as
 select s.display_name,(s.total_points+s.bonus_points)::bigint as total_points,coalesce(w.points,0)::bigint as weekly_points,s.bonus_points
 from public.habla_scores s left join public.habla_weekly_scores w on w.user_id=s.user_id and w.week_start=date_trunc('week',now() at time zone 'Asia/Jerusalem')::date where s.enabled;
revoke all on public.habla_leaderboard from public,anon,authenticated;
grant select on public.habla_leaderboard to authenticated;
-- The private push signing key and job token are never selected by browser roles.
create table public.habla_push_config(id integer primary key check(id=1),job_token text not null,public_key text,private_key text,check((public_key is null)=(private_key is null)));
insert into public.habla_push_config(id,job_token) values(1,replace(gen_random_uuid()::text,'-','')||replace(gen_random_uuid()::text,'-',''));
create table public.habla_push_subscriptions(endpoint text primary key check(char_length(endpoint) between 10 and 2048),user_id uuid not null references public.habla_members(user_id) on delete cascade,p256dh text not null,auth_key text not null,updated_at timestamptz not null default now());
create index habla_push_subscriptions_user_idx on public.habla_push_subscriptions(user_id,updated_at desc);
create table public.habla_reminder_deliveries(user_id uuid not null references public.habla_members(user_id) on delete cascade,reminder_day date not null,status text not null default 'claimed' check(status in ('claimed','sent','failed','expired')),created_at timestamptz not null default now(),primary key(user_id,reminder_day));
alter table public.habla_push_config enable row level security;
alter table public.habla_push_subscriptions enable row level security;
alter table public.habla_reminder_deliveries enable row level security;
revoke all on public.habla_push_config,public.habla_push_subscriptions,public.habla_reminder_deliveries from public,anon,authenticated;
grant select,insert,update,delete on public.habla_push_config,public.habla_push_subscriptions,public.habla_reminder_deliveries to service_role;
create policy habla_push_config_deny on public.habla_push_config for all to anon,authenticated using(false) with check(false);
create policy habla_push_subs_deny on public.habla_push_subscriptions for all to anon,authenticated using(false) with check(false);
create policy habla_push_deliveries_deny on public.habla_reminder_deliveries for all to anon,authenticated using(false) with check(false);
create index habla_events_daily_activity_idx on public.habla_learning_events(user_id,occurred_at) where event_type in ('app_visit','attempt','session','study_segment');
create view public.habla_push_due with (security_invoker=true) as
 select distinct on (s.user_id) s.user_id,s.endpoint,s.p256dh,s.auth_key,(now() at time zone 'Asia/Jerusalem')::date as reminder_day
 from public.habla_push_subscriptions s join public.habla_members m using(user_id)
 where m.enabled and not exists(select 1 from public.habla_learning_events e where e.user_id=s.user_id and e.event_type in ('app_visit','attempt','session','study_segment') and e.occurred_at>=((now() at time zone 'Asia/Jerusalem')::date::timestamp at time zone 'Asia/Jerusalem') and e.occurred_at<(((now() at time zone 'Asia/Jerusalem')::date+1)::timestamp at time zone 'Asia/Jerusalem'))
 and not exists(select 1 from public.habla_reminder_deliveries d where d.user_id=s.user_id and d.reminder_day=(now() at time zone 'Asia/Jerusalem')::date)
 order by s.user_id,s.updated_at desc,s.endpoint;
revoke all on public.habla_push_due from public,anon,authenticated;
grant select on public.habla_push_due to service_role;
commit;