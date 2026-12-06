# Habla 1.8.3

Normalize pasted invitation codes on submission: strip outer quote/backtick wrappers, whitespace, direction/zero-width formatting controls and optional hyphens; lowercase and require exactly 32 hexadecimal characters before calling the existing redeem endpoint. Increase input capacity and disable autocapitalization/spellcheck. Clear Hebrew format error; password and login handling unchanged. No account or invitation data changed. Tests: 17 synthetic normalization cases, 5 simulated form submission cases, JavaScript syntax checks. No live invitation redeemed.
