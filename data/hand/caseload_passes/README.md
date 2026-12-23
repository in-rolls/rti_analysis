# Caseload passes (20 Dec 2026)

The two blind model passes behind `data/hand/office_caseload.csv`, kept as the coders wrote them.

- `caseload_pass_a.csv`, `caseload_pass_b.csv`: one row per reply with register content. Pass A covers all 144; pass B, the 91 read a second time. Same columns as `office_caseload.csv`, plus `batch` (c1 to c6), the packet each reply was coded in.
- `entries_pass_a.csv`, `entries_pass_b.csv`: each pass's Format A entries (dates and outcomes only). Same columns as `register_entries.csv`, plus `batch`. Entry numbering can differ between passes (pass B writes `2025:11` where a register restarts its serials each year).
- `notes_pass_a.md`, `notes_pass_b.md`: working notes, by batch. Pass B left notes for batches c1 and c2 only.

`caseload_adjudication.csv` lists every field where the passes disagreed; its `value_a` and `value_b` are the values in these files, and a test checks that. The brief both passes followed is `docs/caseload_brief.md`.

Known issue: for some fully transcribed registers, the settled `disposed_30` differs from a count of `register_entries.csv`, because one pass left out transfers or entries with partly legible dates (MH-013-R1: pass A 16, pass B 11).
