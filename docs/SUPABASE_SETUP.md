# Habla cloud setup — initial draft (not deployed)

The current session has no Supabase database connection. The SQL file is preparation, not applied to a project or tested against a real PostgreSQL instance.

## Deployment gates
1. Confirm the actual Supabase project, Free plan, and connector permissions. Inspect existing schema. Never request or publish DB password, service_role/secret key, or real family credentials.
2. Disable new self-signups and anonymous auth in Auth settings. Create manager and family users via Dashboard or a server-only admin function; use real verified identities or a strong one-time initial password delivered privately. A display name is not an identity. Persist login session; no paid email/SMS provider is required for manual provisioning.
3. Apply the reviewed migration after checking for existing tables. Insert an explicit membership row with the authenticated UUID for the administrator; do not infer admin status from the display name. Provision others through privileged backend code with an independently verified active admin role. Never allow clients to set membership role.
4. Test RLS with two ordinary accounts, one admin account, an unauthenticated client and a disabled account. Each user may read/append only their own learning events; only enabled members can see aggregate leaderboard scores. Scores are client-reported (family trust, not anti-cheat); server scoring/validation needed if adversarial use matters.
5. Implement the browser sync adapter with stable event IDs, per-auth-user queue, append-only deduplication, explicit local-profile import confirmation, account switching isolation, and conflict-safe derived progress. Preserve original local history until verified upload. Do not upload a guest profile to the wrong account. Do not expose raw word-masteries from the private schema. Full server-side scheduling still needs implementation; offline mode necessarily has local information.
6. Implement manager UI via a trusted server endpoint for creating/revoking members; authenticated role checks, input validation, safe credential issuance. Never embed privileged keys. Confirm all server paths before enabling cloud mode.
7. Test offline/online, service suspension, reconnection, duplicate event submission, multiple devices, and account switching. Keep GitHub Pages and offline training independent of Supabase. No paid AI or infrastructure upgrades.

References: https://supabase.com/docs/guides/database/postgres/row-level-security
https://supabase.com/docs/guides/auth/general-configuration
https://supabase.com/docs/guides/auth/users
