# Habla Supabase backend — live database foundation, 2026-12-02

Project Habla, organization Habla app, Free plan, Frankfurt. The database is live; the site v1.5 is still local-only.

The applied migration is recorded as `supabase/migrations/20261202124200_habla_family_core.sql`. Do not apply the archived draft. It creates authenticated membership, immutable per-user learning events, aggregate scores, a security-invoker leaderboard and a non-exposed word mastery table. A private trigger maintains the weekly and total aggregate. Week starts Monday, Asia/Jerusalem. The score is client-reported for trusted family use; exact retransmission of an event ID is idempotent, but independent attempts on two devices are not yet reconciled. No raw mastery data or answers are shared in the leaderboard.

Database checks on the actual project passed using four synthetic identities in a rolled-back transaction: ownership isolation, permitted own writes, denial of cross-user writes and reads, invalid points, role escalation, anonymous/disabled/unapproved access, private mastery access, and duplicate event ID scoring. Zero real auth users and zero real members remained. The security advisor reported one informational item for the deliberately deny-by-default private mastery table; no performance advisories.

## Remaining
1. Provision the first real admin through Supabase Auth (a user-chosen credential, no SMS and no password sent through chat). Assign the verified Auth UUID to the administrator role; never authorize by display name. Restrict self-signups in Auth settings.
2. Implement the client login, authorized roster management, per-account offline event queue and merge logic, and explicit opt-in import of existing local profiles. Do not enable automatic cross-profile upload.
3. Test with real sessions in two devices and a disabled member, plus offline reconnect and duplicate retry. Keep local guest mode functional.
4. Implement private server-side mastery processing if needed. The private table is empty and is not yet used by the scheduler.

No paid plan, SMS service or AI API has been activated. No private keys, passwords, or personal records are stored in GitHub.
