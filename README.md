# Habla · v1.8.1

Free Hebrew-first Argentine Spanish family learning app. [Open Habla](https://rothstein37.github.io/Habla/). See [v1.7 release notes and test checklist](docs/HABLA_V17.md). 3,155 targets, 631 packs, 240 reading passages, 20,531 question variants, A0–B2. Supabase Free cloud accounts by invitation only. No paid AI. Optional Web Push requires browser consent.

## Previous design and curriculum notes

Free, Hebrew-first Spanish learning app hosted on GitHub Pages. A0 is preparation for A1. Vocabulary placement is informed by CEFR descriptors and Instituto Cervantes PCIC, not certified.

## Curriculum
- 3,155 distinct vocabulary targets (2,500 retained + 655 new); 631 packs of five. A0 250, A1 500, A2 755, B1 1,000, B2 650. B2 has 575 core and 75 opt-in specialist/enrichment targets. All four existing levels retain at least their previous unique target counts.
- 19,003 structured question variants across all levels including optional enrichment, plus generated number questions. 3,408 glossary entries; 226 vocabulary entries have authored example sentences. Local glosses may not cover all words or senses.
- 80 B2 grammar, 16 listening, 20 writing and 20 speaking exercises, plus vocabulary and numbers. No paid AI. Open-answer scores are approximate lexical overlap, not full semantic/grammatical assessment; speech feedback uses the browser's transcription.
- Internal adaptive review, five-word focused vocabulary packs, manual confirmation to advance. B2 enrichment opt-in after the core, no specialist material compulsory.
- Progress migration by stable word keys; existing profile IDs, attempts, points, study sessions, and prior pack approvals preserved. Pack numbers may change. Legacy duplicate IDs resolve to canonical words. Old question IDs are recognized for history and same-day score. Local storage remains on the same origin/key.
- Automatic 5/15/30 minute lessons and untimed focused practice. The cloud admin tab is shown only for an enabled authenticated admin; local profiles no longer grant cloud administration.
- Offline cache bumped. Supabase Free integration implemented; first real admin account requires one-time activation. No paid infrastructure enabled.

## Validation and sources
See [CEFR audit and revision](docs/CEFR_AUDIT.md). The original automated PCIC scan was successfully run against all six inventories; its results were screening signals, not automatic word-level classifications. This revision was checked with simulated JavaScript DOM/storage tests across all 631 packs and B2 modes, including migration and optional enrichment. No independent teacher certification or live device test.

## Cloud
See [Habla 1.6 cloud guide](docs/CLOUD_V16.md) and live schema migrations. Supabase Free backend and client are integrated. First real admin account activation and production signed-in device verification remain. Keep free plan; never put service-role credentials or passwords in the public repo.


## v1.8
See [v1.8 release and validation notes](docs/HABLA_V18.md).


## v1.8.1 — learner-selected tuteo

The owner explicitly selected standard Latin American tú/usted/ustedes conjugation instead of Argentine voseo, retaining Argentine everyday vocabulary, locations, and es-AR speech preference. This is an intentional pedagogical hybrid, not a claim that tú is the dominant informal pronoun in Argentina. The generator uses tú and tuteo endings; the authored exercise bank, reading passages, vocabulary examples, prompts, models and explanations were adapted. Historic IDs and canonical keys remain for compatibility. The prior v1.8 Sunday-week, reading playback, feedback and progress-reset behavior remain unchanged. Tests: all 4,490 authored/generated bank entries scanned for the selected retired pronoun/conjugation patterns, all 631 vocabulary packs (16,352 variants) checked for these patterns and MC structure, all 480 reading questions' accepted answers validated, screenshot regression (exact 10, single typo 9, contradictory answer not accepted), tuteo conjugation and reading playback simulated. No native-speaker or real-device audit. 3,155 vocabulary targets and 20,531 structured active variants remain. No paid services.

References: https://www.rae.es/dpd/voseo and https://www.rae.es/dpd/usted.
