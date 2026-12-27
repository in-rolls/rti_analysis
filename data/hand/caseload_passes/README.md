# Caseload passes (20 Dec 2026)

The two blind model passes behind `data/hand/office_caseload.csv`, with the original CSVs preserved. In the working notes, two spellings were normalized to “labeled.”

- `caseload_pass_a.csv`, `caseload_pass_b.csv`: one row per reply with register content. Pass A has 144 summaries and pass B has 91. The summaries include the measures, source references, coding date and `batch` (c1 to c6), the packet each reply was coded in.
- `entries_pass_a.csv`, `entries_pass_b.csv`: each pass's Format A entries, including dates, outcomes, legibility and notes. Same columns as `register_entries.csv`, plus `batch`. Entry numbering can differ between passes (pass B writes `2025:11` where a register restarts its serials each year).
- `notes_pass_a.md`, `notes_pass_b.md`: working notes, by batch. Pass B left notes for batches c1 and c2 only.

The second-pass flag tracks paired summaries. Batch c1 in `entries_pass_b.csv` contains 847 entries for 11 replies without a pass B summary. Keep those entries for review. They do not contribute to the paired comparison. Some source checksums are abbreviated. Match each prefix within its reply in `source_links.csv`.

`caseload_adjudication.csv` lists disagreements on the six counts, the two period dates and `in_period_only`. Its `value_a` and `value_b` are the values in these files, and a test checks that. The brief both passes followed is `docs/caseload_brief.md`.

On December 24, 2026, a recount corrected three fully transcribed registers. The adjudicator had settled `disposed_30` on pass B, which did not match a count of `register_entries.csv` (MH-013-R1: 11, now 16; KA-077-R1: 18, now 19; TN-528-R1: 15, now 14). All three now equal the count, which is also pass A's figure, and a test checks fully transcribed registers with a counted 30-day figure.

For MH-013-R1, page 25, entry 15, the recorded dates are May 17 and June 13, 2026 (27 days). The note gives June 19 as another possible reading (33 days). That reading alone would lower the count to 15.
