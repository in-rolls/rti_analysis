# Caseload passes (20 Dec 2026)

The two blind model passes behind `data/hand/office_caseload.csv`, with the original CSVs preserved. In the working notes, two spellings were normalized to “labeled.”

- `caseload_pass_a.csv`, `caseload_pass_b.csv`: one row per reply with register content. Pass A has 144 summaries and pass B has 91. The summaries include the measures, source references, coding date and `batch` (c1 to c6), the packet each reply was coded in.
- `entries_pass_a.csv`, `entries_pass_b.csv`: each pass's Format A entries, including dates, outcomes, legibility and notes. Same columns as `register_entries.csv`, plus `batch`. Entry numbering can differ between passes (pass B writes `2025:11` where a register restarts its serials each year).
- `notes_pass_a.md`, `notes_pass_b.md`: working notes, by batch. Pass B left notes for batches c1 and c2 only.

The second-pass flag tracks paired summaries. Batch c1 in `entries_pass_b.csv` contains 847 entries for 11 replies without a pass B summary. Keep those entries for review. They do not contribute to the paired comparison. Some source checksums are abbreviated. Match each prefix within its reply in `source_links.csv`.

`caseload_adjudication.csv` lists disagreements on the six counts, the two period dates and `in_period_only`. Its `value_a` and `value_b` are the values in these files, and a test checks that. The brief both passes followed is `docs/caseload_brief.md`.

A recount from `register_entries.csv` raised the 30-day count from 11 to 16 for MH-013-R1 and from 18 to 19 for KA-077-R1. A test checks every fully transcribed register with a counted 30-day figure.

For TN-528-R1, Annexure A, page 4, entry 15, pass A read July 10 and pass B read July 20. Gaurav Sood and Codex favored July 20 on review. The August 12 dispatch took 23 days on that reading and 33 on the other. Correcting the transcription keeps the office count at 15.

For MH-013-R1, pages 25–26, entry 15, the recorded dates are May 17 and June 13, 2026 (27 days). The note gives June 19 as another possible reading (33 days). That reading alone would lower the count to 15.
