begin;
alter table public.habla_members add column login_key text unique;
alter table public.habla_members add column auth_email text unique;
alter table public.habla_members add constraint habla_login_pair check ((login_key is null)=(auth_email is null));
create table public.habla_invites (
 code_hash text primary key check(code_hash ~ '^[0-9a-f]{64}$'),
 display_name text not null check(char_length(display_name) between 1 and 35),
 login_key text not null check(char_length(login_key) between 1 and 70),
 member_role text not null check(member_role in ('admin','learner')),
 initial_level text not null check(initial_level in ('A0','A1','A2','B1','B2')),
 purpose text not null default 'create' check(purpose in ('create','reset')),
 target_user_id uuid references public.habla_members(user_id) on delete cascade,
 created_by uuid references public.habla_members(user_id) on delete set null,
 created_at timestamptz not null default now(),
 expires_at timestamptz not null,
 used_at timestamptz,
 claim_id uuid,
 check((purpose='reset')=(target_user_id is not null))
);
alter table public.habla_invites enable row level security;
revoke all on public.habla_invites from public,anon,authenticated;
grant select,insert,update,delete on public.habla_invites to service_role;
create policy habla_invite_deny_client on public.habla_invites for all to anon,authenticated using(false) with check(false);
create policy habla_mastery_deny_client on habla_private.word_mastery for all to anon,authenticated using(false) with check(false);
commit;