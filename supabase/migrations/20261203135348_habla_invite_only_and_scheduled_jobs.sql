begin;
create function habla_private.require_invitation_for_auth_user() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if new.email is null or new.email not like 'u-%@habla.example.com' or not exists(
  select 1 from public.habla_invites i where i.purpose='create' and i.provision_email=new.email
  and i.claim_id::text=new.raw_app_meta_data->>'habla_invite_claim' and i.used_at is not null
  and i.used_at>=now()-interval '10 minutes' and i.expires_at>i.used_at
 ) then raise exception 'Habla invitation required' using errcode='42501';end if;
 return new;
end; $$;
revoke all on function habla_private.require_invitation_for_auth_user() from public,anon,authenticated;
create trigger habla_require_invitation before insert on auth.users for each row execute function habla_private.require_invitation_for_auth_user();
create extension if not exists pg_cron;
create extension if not exists pg_net;
create function habla_private.queue_daily_reminders() returns bigint
language plpgsql security invoker set search_path='' as $$
declare t text; request_id bigint;
begin
 if extract(hour from now() at time zone 'Asia/Jerusalem')<>20 then return null;end if;
 select job_token into t from public.habla_push_config where id=1;
 select net.http_post(url=>'https://shkwgiyjduochsicpsdy.supabase.co/functions/v1/habla-push',
  body=>'{"action":"run"}'::jsonb,headers=>jsonb_build_object('Content-Type','application/json','x-habla-job',t),timeout_milliseconds=>60000) into request_id;
 return request_id;
end; $$;
revoke all on function habla_private.queue_daily_reminders() from public,anon,authenticated;
select cron.schedule('habla-weekly-bonuses','5 * * * *','select habla_private.award_weekly_bonuses()');
select cron.schedule('habla-daily-reminders','0 * * * *','select habla_private.queue_daily_reminders()');
commit;