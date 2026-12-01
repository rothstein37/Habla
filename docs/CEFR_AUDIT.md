# CEFR vocabulary audit · 2026-11-30

## Standards
CEFR is a competence framework, not a universal vocabulary list. See [Council of Europe descriptors](https://www.coe.int/en/web/common-european-framework-reference-languages/cefr-descriptors-search) and [official Spanish reference inventories](https://cvc.cervantes.es/ensenanza/biblioteca_ele/plan_curricular/indice.htm) (PCIC sections 8 and 9). A0 is a Habla starter course, not a certified CEFR level; some A1 items can be introduced there with support.

## Current snapshot
v1.4 has 2,505 entries in 501 packs, 2,500 unique normalized targets (250/499/752/999 newly introduced targets respectively). The original level labels are pedagogical estimates. Audit evidence: [PCIC A1–A2](https://cvc.cervantes.es/ensenanza/biblioteca_ele/plan_curricular/niveles/09_nociones_especificas_inventario_a1-a2.htm), [PCIC B1–B2](https://cvc.cervantes.es/ensenanza/biblioteca_ele/plan_curricular/niveles/09_nociones_especificas_inventario_b1-b2.htm).

| Habla item | Current | Documented example in PCIC | Reference |
|---|---|---|---|
| mesa | A0 | A1 | 9.10.4 |
| farmacia | A1 | A1 | 9.13.5 |
| maleta | A1 | A1 | 9.14.1 |
| lavadora | A1 | A2 | 9.10.4 |
| cajero automático | A2 | A2 | 9.11.3 |
| gripe | A1 | A2 | 9.13.1 |
| congelador | A1 | B1 | 9.10.4 |
| rodilla | A1 | B1 | 9.1.1 |
| tobillo | A1 | B1 | 9.1.1 |
| ático | A2 | B2 | 9.10.2 |
| cuenta corriente | A2 | B2 | 9.11.3 |
| despido | A2 | B2 | 9.7.4 |
| cláusula (contract) | B1 | B2 | 9.7.5 |

The context and meaning are important: mentions do not mean that a word is prohibited earlier, or that all senses belong to the listed level.

Manual review of all four source pools identified broad risk areas:
- A0: keep a compact survival-language core; much of the 250-item course is supported A1 preparation, not necessarily Pre-A1 mastery.
- A1: move detailed medical, household, shopping and occupational vocabulary to A2/B1 where appropriate. Prioritize high-frequency daily needs.
- A2: banking/insurance, employment, medical and abstract civic terms are often closer to B1/B2. Prioritize practical transactions and everyday conversation.
- B1: distinguish general intermediate vocabulary from specialist/formal material. Terms like acuífero, potabilización, escalabilidad, fiscalidad, and rescisión should be treated as advanced candidates (B2+ or specialist), not mandatory B1 items. This is pedagogical judgment, not an official word-level citation.

`tools/cefr_audit.py` compares every existing target to PCIC sections 8/9 across A1–C2, reporting literal and token-only matches separately. It never assigns an official level from absence or edits the app. Run `python3 tools/cefr_audit.py` in the repository from an internet-enabled environment. It can also use six locally obtained HTML copies, or run its built-in fixture with `--fixtures`. No inventory source text is published. Exact source mentions are not automatic CEFR classifications.

Next: review the per-target output for meaning, resolve specialist terms and unmatched items, and construct stable-ID curriculum migration with previously attempted words and approvals preserved. Do not rearrange the live packs based only on token matches. No B2/C1 course or certified assessment has been added. The initial manual source inspection was followed by a successfully completed remote matching audit (see results below).

## Verified matching run

[GitHub Actions run 46508711591](https://github.com/rothstein37/Habla/actions/runs/46508711591), completed successfully on 2026-11-30. All six PCIC inventories were fetched; parser fixture and six source sanity checks passed. All 2,505 rows were processed. The CSV artifact contains the entire row-level report and is retained by GitHub for seven days. A permanent list of later-literal-mention candidates is stored beside this report.

| Habla level | Rows | Earliest literal same level | Later literal mention | Earlier literal mention | Token only | No literal/token match | A0 separate literal review |
|---|---:|---:|---:|---:|---:|---:|---:|
| A0 | 250 | 0 | 0 | 0 | 30 | 37 | 183 |
| A1 | 500 | 142 | 246 | 0 | 40 | 72 | 0 |
| A2 | 755 | 44 | 415 | 24 | 65 | 207 | 0 |
| B1 | 1000 | 35 | 378 | 10 | 78 | 499 | 0 |

Later literal mentions total 1,039 (A1: 246; A2: 415; B1: 378). This is a screening result, **not a count of incorrect levels**. Examples such as estación or letra demonstrate that an earlier use embedded in a collocation, another chapter, a variant or a different sense may be missed by this strict literal matching. Modern technological terms may be missing entirely. No match does not imply a level. Results are not sufficient to automatically reassign words.

Existing live vocabulary levels and packs are unchanged. Next revision requires semantic review and stable-ID migration rather than automatic reassignment based on these candidates. No official CEFR certification is asserted.

## v1.5 pedagogical revision — 2026-12-01

The preceding audit is the **v1.4 baseline**, not the status of the revised curriculum. The v1.5 revision uses the PCIC source check as screening evidence, plus pedagogical judgment about everyday utility, meaning and topic. It does not use literal earliest mentions as automatic classifications. Adjacent-level placement can be intentional. A0 is supported pre-A1 preparation; some A1 items are deliberately introduced there.

- All 2,500 prior normalized learning targets are retained. Five old duplicate row IDs map to the original canonical IDs. Added 655 distinct words/expressions. Reassigned 839 existing targets; see the machine-readable change list below. No level has a smaller unique inventory.
- A0: 250; A1: 500; A2: 755; B1: 1,000; B2: 650 (575 general-course targets and 75 optional specialist/enrichment targets, not required B2 material). Total: 3,155 targets, 631 five-word packs; 3,080 core targets plus 75 optional.
- Examples of adjustments: household tasks and illness vocabulary to A2; practical employment, contracts, complaints and travel complexities to B1; formal/abstract argumentation and financial/legal vocabulary to B2. New basic verbs such as ser, tener, poder and llamarse are placed early in A0. Narrow specialist terms (e.g. acuífero, potabilización, escalabilidad) remain accessible only as opt-in enrichment at the end of B2.
- Added 80 B2 grammar questions, 16 listening questions and 20 each writing/speaking prompts, plus a higher-number range. Local feedback remains heuristic. Most vocabulary targets still use recognition/recall/listening/writing/speaking formats without individually authored contextual examples (226 entries have examples).
- Reordered packs use stable lexical IDs/normalized keys. Existing approved packs are migrated into approved-word sets once; existing attempts, scores and sessions are retained. Old question IDs are mapped for history and same-day scoring. A learner may see a changed pack number; no new word is treated as approved merely because it occupies an old pack index. Optional enrichment requires deliberate opt-in after the B2 core.
- Simulated DOM/storage tests verified all 631 five-word packs, unique IDs and valid choices, preservation of all prior vocabulary and legacy approvals, idempotent migration, alias handling, same-day score deduplication, pack advancement confirmation, all B2 skill modes, opt-in enrichment and local admin/level navigation. No real-device or independent linguistic QA yet.

| Level | Words | Packs | Vocabulary variants | Other authored exercise variants |
|---|---:|---:|---:|---:|
| A0 | 250 | 50 | 1377 | 284 |
| A1 | 500 | 100 | 2615 | 532 |
| A2 | 755 | 151 | 3832 | 945 |
| B1 | 1000 | 200 | 5055 | 962 |
| B2 | 650 | 130 | 3265 | 136 |

The reassignments are logged in [cefr-v15-revision.csv](cefr-v15-revision.csv). This is a pedagogical adaptation informed by the PCIC, not an official word-level CEFR certification or an exhaustive semantic audit of every entry. The pre-existing 1,039 screening flags were not blindly transferred. Specialized and borderline terms may need later teacher review.
