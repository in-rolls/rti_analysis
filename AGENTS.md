# Working in this repository

Instructions for anyone, person or agent, changing the data or the analysis. Each rule says why, because the reasons come from mistakes this project has already made.

## The pipeline in one paragraph

Originals live on the shared Drive (`RTI_RAW`) and never enter git. `data/raw_manifest.csv` pins them by path hash and checksum. `make rebuild` turns the pinned originals into `data/derived/` and writes `data/derived/build_stamp.csv`. Hand-coded readings of documents live in `data/hand/`. `make check` runs the analysis from `data/derived/` and `data/hand/`, builds the paper, and runs the tests, lint and privacy check. The analysis stops if the derived files do not match the stamp.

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

6. **Pin, then analyze; change the pins only on purpose.** Do not move or rename files on Drive after a freeze. If they move, rerun `scripts/write_manifest.R`, check that every previously pinned checksum is still pinned, rebuild, and record what changed in `docs/data.md`. *Why:* 112 reply documents were reorganized after the 2 December freeze; the data were intact, but `verify-raw` and `rebuild` failed until the manifest was re-pinned.

7. **Nothing drops silently.** A stage that reads files says how many it read, how many it matched, and stops on what it could not classify. *Why:* a status page named `TG-93.png` was skipped for weeks because file names needed three-digit ids.

8. **Write the check so it can fail, and show that it fails.** For a new assertion or test, break the input on purpose once and confirm the check catches it. *Why:* the old checks passed with stale derived data; the build-stamp test now edits the freeze, the manifest and a derived file one at a time.

9. **Numbers in prose are generated.** The README comes from `docs/README.md.in` and the paper's numbers from `tabs/macros.tex`, both written by `scripts/08_write_paper_values.R`. Never type a result into prose. After changing data, search the docs for every number it feeds.

10. **Say who coded what.** Model coding is labeled as such. A single reading is marked single-coded until the blind second pass and the adjudication are done. Agreement between two model passes is not accuracy; no person has yet checked the codes. Never describe model-coded results as validated.

11. **Show the human the data.** When a stage produces a new kind of output, put rows beside the documents they came from in front of a person before building on them. A passing test shows the code did what it was told, not that it was told the right thing.

12. **Privacy.** Quotes and remarks keep the office's words only: names, phone numbers, email addresses and registration numbers are replaced with `[redacted]`. `make privacy` must pass, and Indian-script names need a separate reading because the automated check cannot catch them.

13. **Code standards.** `make lint` passes clean (styler formats with `make format`). Comments say why, not what. American spelling (codespell runs in CI).

## When you finish a change

- `make check` passes, and `make rebuild` was rerun if any rebuild stage, `data/hand/event_kinds.csv`, `match_fixes.csv`, `status_page_reads.csv` or the manifest changed.
- Before and after counts are shown for every number the change moves, with the applications that moved.
- The PR description lists the decisions taken, separates what was verified from what was inferred, and says what is still open.
