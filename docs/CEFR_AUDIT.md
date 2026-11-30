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

Next: review the per-target output for meaning, resolve specialist terms and unmatched items, and construct stable-ID curriculum migration with previously attempted words and approvals preserved. Do not rearrange the live packs based only on token matches. No B2/C1 course or certified assessment has been added. The initial audit used manual source inspection; complete remote matching is not yet verified.
