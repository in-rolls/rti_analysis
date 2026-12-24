# Caseload passes (20 Dec 2026)

The two blind model passes behind `data/hand/office_caseload.csv`, kept as the coders wrote them.

- `caseload_pass_a.csv`, `caseload_pass_b.csv`: one row per reply with register content. Pass A covers all 144; pass B, the 91 read a second time. Same columns as `office_caseload.csv`, plus `batch` (c1 to c6), the packet each reply was coded in.
- `entries_pass_a.csv`, `entries_pass_b.csv`: each pass's Format A entries (dates and outcomes only). Same columns as `register_entries.csv`, plus `batch`. Entry numbering can differ between passes (pass B writes `2025:11` where a register restarts its serials each year).
- `notes_pass_a.md`, `notes_pass_b.md`: working notes, by batch. Pass B left notes for batches c1 and c2 only.

`caseload_adjudication.csv` lists every field where the passes disagreed; its `value_a` and `value_b` are the values in these files, and a test checks that. The brief both passes followed is `docs/caseload_brief.md`.

Corrected on 24 Dec 2026: for three fully transcribed registers the adjudicator had settled `disposed_30` on pass B, which did not match a count of `register_entries.csv` (MH-013-R1: 11, now 16; KA-077-R1: 18, now 19; TN-528-R1: 15, now 14). All three now equal the count, which is also pass A's figure, and a test keeps every fully transcribed register equal to its entries.
