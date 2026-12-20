# Brief: extract each office's RTI caseload figures from its reply

Indian public offices answered our RTI application asking for their register of RTI applications for **1 August 2025 to 31 July 2026**. Each reply in your packet has already been coded as sending register content in one of three forms:
- **A**: application-level entries (one line per RTI application received);
- **B**: counts by month, quarter or category;
- **C**: totals for a period.

Your job is to record the **numbers** each reply gives about the office's own RTI caseload, and, for Form A, to transcribe each entry's dates and outcome so the counts can be recomputed by script. You do not judge whether the reply was full or partial; that is done.

## Read first
- Your packet (given in your task): one row per file per reply, with `reply_id`, the coded `form`, `md5`, `pages`, `full_path`. Open files only from `full_path`, read-only. Read every page of every file, as images where needed (English, Hindi, Marathi, Tamil, Kannada, Telugu). For PDFs with a text layer you may also use `pdftotext -layout` to help, but check what you take against the page image.
- `docs/coding.md`, section "What each reply supplied, item by item", for what Forms A, B and C mean.
- Do not open any other file in the repository or on Drive, and do not look at existing codes.

## Privacy (strict)
Never write applicants' names, addresses, phone numbers, email addresses, registration or application numbers, or the subject of any application. Entries are identified only by their serial number as printed (or by position if none) and the page.

## What to write (in the output folder named in your task)

### 1. `caseload.csv`: one row per reply in your packet
Header:
`reply_id,app_id,form,period_start,period_end,period_note,offices_covered,received,received_how,disposed_total,disposed_total_how,disposed_30,disposed_30_how,rejected,rejected_how,transferred,transferred_how,pending,pending_how,pending_on,in_period_only,adds_up,source_md5,pages,coded_by,coded_on,note`

- `period_start`, `period_end` (YYYY-MM-DD): the period the figures actually cover, as the reply shows it. For Form A, the dates of the first and last entry listed. `period_note`: one short phrase if the period is unclear (e.g. "calendar 2025", "no dates; serials 1-37").
- `offices_covered`: short words (e.g. "this office", "district, 4 taluks", "whole department").
- For each measure (`received`, `disposed_total`, `disposed_30`, `rejected`, `transferred`, `pending`): the number, and in `<measure>_how` one of:
  - `stated`: the office prints the figure for the period;
  - `summed`: you added monthly, quarterly or category figures (say which in `note`);
  - `counted`: you counted Form A entries (must equal the count from `entries.csv` under the rules below);
  - `zero_stated`: the office prints 0 or "nil";
  - `not_given`: no figure and none can be derived. Leave the number blank.
- Figures are for **1 Aug 2025 to 31 Jul 2026** wherever the reply allows it (`in_period_only` = yes). If the reply's figures cover a different period and cannot be cut to ours, record them for the period they cover, set `in_period_only` = no, and give that period in `period_start`/`period_end`.
- `disposed_30`: applications disposed of within 30 days of receipt. For Form A, an entry counts if both dates are legible and disposal is at most 30 days after receipt. A statement that "all were disposed of within time" with a count of received gives `disposed_30` = that count, how `stated`.
- `pending` and `pending_on`: the number pending and the date it refers to (often the end of the period).
- `adds_up`: `yes` if received = disposed_total + rejected + transferred + pending (where all are given), `no` if they are given and do not add up (say by how much in `note`), `na` if not enough figures are given.
- `source_md5` and `pages`: the file and page range the figures come from (e.g. "3-14").
- `coded_by`: exactly the label in your task. `coded_on`: 2026-12-20.

### 2. `entries.csv`: Form A replies only, one row per entry
Header:
`reply_id,source_md5,page,entry_no,received_on,disposed_on,outcome,in_period,legible,note`

- `entry_no`: the serial number as printed; if none, `p<page>-<n>` by position on the page.
- `received_on`, `disposed_on`: YYYY-MM-DD, blank if not shown or not legible.
- `outcome`: `supplied`, `rejected`, `transferred`, `pending`, `disposed` (disposed with no more detail), `fee_demanded`, `unknown`.
- `in_period`: `yes` if `received_on` is between 2025-08-01 and 2026-07-31, `no` if outside, `unknown` if no date.
- `legible`: `yes`, `partly`, `no`.
- No names, numbers or subjects. `note` only for a reading doubt.
- For Form A, `received` in caseload.csv (`counted`) = the number of entries with `in_period` = yes, and `disposed_30` = those of them with both dates legible and disposal within 30 days. If many entries lack dates, say so in `note` and give the count anyway.

### 3. `notes.md`
Per reply, two or three lines: what the figures are, anything that does not add up, any page you could not read.

## Judgement
- Record what the page shows, not what the letter claims. A total printed in the letter but contradicted by the enclosed register: record the register count as `counted`, and the letter's figure in `note`.
- Do not guess dates or numbers. Unreadable means blank plus a note.
- If a reply in your packet turns out to have no figures at all (e.g. only a narrative), write its caseload row with every measure `not_given` and say why in `note`.
- Return a summary of under 200 words: replies done, entries transcribed, and doubts. Do not paste the CSVs.
