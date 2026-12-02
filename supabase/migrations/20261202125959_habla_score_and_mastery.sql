begin;
create table habla_private.scored_question_days (
 user_id uuid not null references public.habla_members(user_id) on delete cascade,
 question_key text not null check(char_length(question_key) between 1 and 160),
 practice_day date not null,
 event_id text not null,
 primary key(user_id,question_key,practice_day)
);
alter table habla_private.scored_question_days enable row level security;
revoke all on habla_private.scored_question_days from public,anon,authenticated;
create policy habla_scored_deny_client on habla_private.scored_question_days for all to anon,authenticated using(false) with check(false);
create function habla_private.normalize_attempt_score() returns trigger language plpgsql security definer set search_path='' as $$
declare q text; inserted int; prior jsonb;
begin
 if new.event_type<>'attempt' then return new;end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.user_id::text,0));
 select e.payload into prior from public.habla_learning_events e where e.user_id=new.user_id and e.event_id=new.event_id;
 if found then new.payload=prior;return new;end if;
 q=new.payload->>'question_key';
 if q is null or char_length(q) not between 1 and 160 then raise exception 'invalid question key' using errcode='23514';end if;
 if jsonb_typeof(new.payload->'points') is distinct from 'number' or (new.payload->>'points') !~ '^(10|[0-9])$' then raise exception 'invalid points' using errcode='23514';end if;
 insert into habla_private.scored_question_days(user_id,question_key,practice_day,event_id)
 values(new.user_id,q,(new.occurred_at at time zone 'Asia/Jerusalem')::date,new.event_id) on conflict do nothing;
 get diagnostics inserted=row_count;
 if inserted=0 then new.payload=jsonb_set(new.payload,'{points}','0'::jsonb);end if;
 return new;
end $$;
revoke all on function habla_private.normalize_attempt_score() from public,anon,authenticated;
create trigger habla_normalize_attempt_score before insert on public.habla_learning_events for each row execute function habla_private.normalize_attempt_score();
create index habla_events_word_history on public.habla_learning_events(user_id,(payload->>'word_key'),occurred_at,event_id) where event_type='attempt';
create function habla_private.refresh_word_mastery() returns trigger language plpgsql security definer set search_path='' as $$
declare w text; r record; stage_now integer:=0; due timestamptz; last_id text;
begin
 if new.event_type<>'attempt' then return new;end if;
 w=new.payload->>'word_key';
 if w is null or char_length(w) not between 1 and 120 or new.payload->>'result' not in ('correct','incorrect','accent') then return new;end if;
 -- Same per-user lock is held by the BEFORE trigger. Recompute from ordered history to handle offline delivery.
 for r in select e.event_id,e.occurred_at,e.payload->>'result' as result from public.habla_learning_events e where e.user_id=new.user_id and e.event_type='attempt' and e.payload->>'word_key'=w and e.payload->>'result' in ('correct','incorrect','accent') order by e.occurred_at,e.event_id loop
  if r.result='correct' then
   if stage_now=0 or due is null or r.occurred_at>=due then
    stage_now=least(5,stage_now+1);
    due=r.occurred_at+make_interval(days=>(array[1,3,7,14,30])[stage_now]);
   end if;
  else stage_now=greatest(0,stage_now-1);due=r.occurred_at+interval '15 minutes';end if;
  last_id=r.event_id;
 end loop;
 if due is not null then
  insert into habla_private.word_mastery(user_id,word_key,stage,review_after,last_event_id) values(new.user_id,w,stage_now,due,last_id)
  on conflict(user_id,word_key) do update set stage=excluded.stage,review_after=excluded.review_after,last_event_id=excluded.last_event_id;
 end if;
 return new;
end $$;
revoke all on function habla_private.refresh_word_mastery() from public,anon,authenticated;
create trigger habla_refresh_word_mastery after insert on public.habla_learning_events for each row execute function habla_private.refresh_word_mastery();
commit;