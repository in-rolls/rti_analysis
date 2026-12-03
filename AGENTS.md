# Working in this repository

Instructions for anyone, person or agent, changing the data or the analysis. Each rule says why, because the reasons come from mistakes this project has already made.

## The pipeline in one paragraph

Originals live on the shared Drive (`RTI_RAW`) and never enter git. `data/raw_manifest.csv` pins them by path hash and checksum. `make rebuild` turns the pinned originals into `data/derived/` and writes `data/derived/build_stamp.csv`. Readings of documents that are made by judgment rather than computed live in `data/hand/`. Despite the folder's name, "hand" does not mean made by a person: rows are made by model agents unless the row or file says otherwise. The exception so far is the five pages in `status_page_reads.csv`, which Gaurav read by eye. No row has yet been checked against its document by a person. `make check` runs the analysis from `data/derived/` and `data/hand/`, builds the paper, and runs the tests, lint and privacy check. The analysis stops if the derived files do not match the stamp.

```sh
export RTI_RAW="/path/to/shared/drive/rti"
make verify-raw   # every pinned original present and unchanged
make rebuild      # originals -> data/derived/, writes the build stamp
make check        # analysis, paper, tests, lint, privacy
```

## Rules

1. **A correction is a row in a source table, never a special case in code.** If reading a document changes how an application is counted, record the reading in `data/hand/` with the file and page it rests on and a sentence saying what the document shows. Code applies rules to rows; it does not name applications (assertions in `stopifnot` and tests may). *Why:* a one-off fix in code cannot be reviewed, survives the next rebuild silently, and cannot be checked against the document.
   - What an email actually is, when its content contradicts its template: `event_kinds.csv`.
   - Which application an unmatched email belongs to: `match_fixes.csv`.
   - A status page the reader cannot classify: `status_page_reads.csv`.
   - The first office's reply: `responses_coded.csv`; replies from other offices after it (the transferee, other branches): `later_replies.csv`.
   - Each refusal ground, with the office's words: `refusal_reasons.csv`.

2. **Every pinned input is read by the pipeline, or the gap is the first thing reported.** *Why:* the status pages were pinned but "not yet coded" for a month. Reading them turned up three missed office actions, seven applications whose fee was never paid, and the evidence that Telangana's rate is silence rather than missing data.

3. **Read the document, not the label.** A portal email's template, an email's subject and a status badge are claims about a document. *Why:* MH-005's "office email" was a transfer letter delivered late, and KA-061's "returned to applicant" notice was the portal closing a transfer. Counting the labels moved reply dates by weeks.

4. **The application is the unit, but events are what happened.** One application can have a transfer, a late copy of the transfer letter, a reply from the office it went to, and a fee demand. A reply is the earliest non-transfer event from any office; information supplied is the earliest reply from any office that supplied some. Do not let one event's code overwrite another's date. *Why:* coding a whole application "transferred" once erased a reply that came from the transferee.

5. **Check the denominator, not only the numerator.** "Filed" means the application reached an officer. *Why:* seven Telangana applications were counted as filed and unanswered, though their status pages show the fee was never paid and the portal never sent them on.

6. **Pin, then analyze; change the pins only on purpose, and make the pins portable.** Do not move or rename files on Drive after a freeze. If they move, rerun `scripts/write_manifest.R`, check that every previously pinned checksum is still pinned, rebuild, and record what changed in `docs/data.md`. A pin has to mean the same file on every machine. Drive titles can hold characters a file system cannot (`/`), and each client translates them differently. Before blaming a move, compare the file's Drive title, location and dates. *Why:* 112 reply documents looked "moved and renamed" after the 2 December freeze. They had not moved. Their titles contain `/`, spaces or brackets (`Response_DL-006_14/10/2026`), which Google Drive for desktop wrote as `Response_DL-006_14 10 2026.pdf` and a web download wrote as `Response_DL-006_14_10_2026.pdf`. Each manifest verified only on the machine that wrote it, until `hash_path` was changed to hash a normalized path that every client agrees on.

7. **Nothing drops silently.** A stage that reads files says how many it read, how many it matched, and stops on what it could not classify. *Why:* a status page named `TG-93.png` was skipped for weeks because file names needed three-digit ids.

8. **Write the check so it can fail, and show that it fails.** For a new assertion or test, break the input on purpose once and confirm the check catches it. *Why:* the old checks passed with stale derived data; the build-stamp test now edits the freeze, the manifest and a derived file one at a time.

9. **Numbers in prose are generated.** The README comes from `docs/README.md.in` and the paper's numbers from `tabs/macros.tex`, both written by `scripts/08_write_paper_values.R`. Never type a result into prose. After changing data, search the docs for every number it feeds.

10. **Say who coded what.** Model coding is labeled as such. A single reading is marked single-coded until the blind second pass and the adjudication are done. Agreement between two model passes is not accuracy; no person has yet checked the codes. Never describe model-coded results as validated. Every row in `data/hand/`, and every row of the tracker's `overrides.csv`, records who made it: a named person, or the agent and the session it ran in. *Why:* 44 of the 45 overrides can be traced to the agent session that wrote them. KA-150's, which makes KA-150 count as filed, cannot, so a correct entry has no author on record.

11. **Show the human the data.** When a stage produces a new kind of output, put rows beside the documents they came from in front of a person before building on them. A passing test shows the code did what it was told, not that it was told the right thing.

12. **Privacy.** Quotes and remarks keep the office's words only: names, phone numbers, email addresses and registration numbers are replaced with `[redacted]`. `make privacy` must pass, and Indian-script names need a separate reading because the automated check cannot catch them.

13. **Code standards.** `make lint` passes clean (styler formats with `make format`). Comments say why, not what. American spelling (codespell runs in CI).

14. **Missing means looked for and not found, by reading.** To say a document is missing from Drive, open the candidates and compare page against page. A checksum or an image match can show that two files are the same. It cannot show that a letter is absent, because the same page photographed twice matches neither. When a check cannot decide, report the document as unverified, not missing. *Why:* MH-053's 15 October fee letter was judged absent from Drive because a WhatsApp copy matched no Drive file by checksum or thumbnail. It was on Drive under its own name, photographed separately.

15. **A portal page is read in full.** Record the status label, its date, and any reply or remark text under it. The label alone can hide the answer. *Why:* DL-024's status page said only "disposed". The reply under it, offering inspection, was missed until the page text was read.

## Rules for the research assistants

These keep the archive usable. They go to the RAs in their own words, not as a link to this file.

- **Every reply goes on Drive**, in `rti responses`, the day it arrives: letters, portal downloads, emails the office sent, and photos of anything received by post. WhatsApp is only a heads-up. *Why:* 16 files shared in the team's WhatsApp group were not in the shared Drive folder. 13 had never been uploaded, 2 had gone to an RA's personal Drive, and one held a page already in the folder under its own name. Six applications gained a coded reply from them, and two of those (TN-260, TN-281) had been counted as no response.
- **Name files `Response_<ID>_<ddmmyyyy>.pdf`**, for example `Response_DL-006_14102026.pdf`, with no slashes, spaces or brackets, and with the extension. Add `_2`, `_3` for further documents. *Why:* titles such as `Response_DL-006_14/10/2026` cannot be pinned portably (rule 6).
- **Never move, rename or delete a file once it is uploaded.** If a name is wrong, tell the team. Do not fix it yourself.
- **Save each status check** in `RTI Status` as `Status_<ID>_<ddmmyyyy>.pdf`, as the full page including any reply or remark. Where the portal has an action history, save that page as well.

## When you finish a change

- `make check` passes, and `make rebuild` was rerun if any rebuild stage, `data/hand/event_kinds.csv`, `match_fixes.csv`, `status_page_reads.csv` or the manifest changed.
- Before and after counts are shown for every number the change moves, with the applications that moved.
- The PR description lists the decisions taken, separates what was verified from what was inferred, and says what is still open.
