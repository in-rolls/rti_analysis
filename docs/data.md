# Data and provenance

## The chain

```
raw emails, attachments ─┐
RA sheets (frozen)       ├─ scripts/rebuild_raw.R ──> data/derived/ ─┐
overrides, hand fixes    │                                  │
frames, assignment lists ┘                                  ├─ scripts/99_run_all.R ──> tables, figures
                                                            │
reply PDFs ── read by two coders and an adjudicator ──> data/hand/ ─┘
```

Everything reruns from the originals except what is made by judgment: the reply coding and the small files listed below. Those were made by model agents unless a row or file says otherwise (see `AGENTS.md`); no row has yet been checked by a person. They can be audited against the originals or redone, but not recomputed.

## Originals

The originals carry filer names and addresses, phone numbers, inbox addresses, one-time passwords and payment references, and one reply is larger than GitHub's file limit. They stay in the shared Drive folder `rti/`. `data/raw_manifest.csv` pins each file by checksum, with its path hashed because paths can hold inbox and filer names, so anyone can confirm they have what this analysis used.

| Input | Where in `rti/` | Files | Used for |
| --- | --- | ---: | --- |
| Raw emails from the 3 filing inboxes | `email_tracker/raw/` | 351 batches, 2,165 unique messages | Acknowledgments, notices, transfers, fees, office replies |
| Email attachments | `email_tracker/attachments/` | 122 | Registration numbers quoted in replies |
| RA filing sheets as of the data date | `raw_snapshots/2026-12-02/ra_sheets/` | 18 tabs | Registration numbers, filing dates, RA notes |
| Tab rules, overrides, matching stop words | `raw_snapshots/2026-12-02/` | 3 | Which tabs count; earlier manual matches |
| Reply documents | `rti responses/` | 340 | Reply coding |
| Portal status pages saved by the RAs | `RTI Status/` | 319 | Read by `scripts/read_status_pages.R` into `data/derived/status_pages.csv` |
| Filing receipts | `Filed_RTI/` | 994 | Filing audit |

Only the RA sheets and overrides get overwritten, so only they are copied to the dated folder. The live RA sheets are Google Sheets; these copies are their hourly CSV mirror on the data date. Emails, attachments, PDFs and receipts only get added to, so the manifest pins them where they are. Messages dated after the data date are ignored.

## Frames and assignment lists

These are public, so the project does not copy them. `data/upstream.csv` pins each file to a commit and a checksum, and it is downloaded on first run into the gitignored `data/upstream/`. A different checksum stops the run.

| Files | Repository |
| --- | --- |
| Tamil Nadu frame and assignment list | `in-rolls/rti` |
| Telangana frame and two assignment lists | `in-rolls/rti` |
| Karnataka frame and assignment list | `in-rolls/rti` |
| Delhi and Maharashtra frame and two assignment lists | `in-rolls/rti` |

All inputs now come from the consolidated fieldwork repository. Its `docs/source_manifest.csv` maps them to their original state repositories, revisions, and hashes. Consolidation changed their locations, not their contents.

This keeps the chain connected from frame to sample to analysis. On 30 October 2026 the samplers in the three state repositories were rerun on fresh clones, and their frames and seeds regenerated every assignment list with no file changed. Tamil Nadu's sampler in `in-rolls/rti` was not rerun; its list is byte-identical to the copy used since the first cut.

## Reference text

`data/reference/rti_act_sections.csv` holds the text of each RTI Act section cited in a refusal, with the version in force, the date it took effect, a neutral gloss, and the source address, retrieval date and SHA-256 of the source PDF. India Code was unreachable on 2 December 2026, so the text comes from India Code's own PDFs as archived by the Internet Archive. It was cross-checked against India Code's 2024 edition and a copy of the 2005 Gazette text. Section 8(1)(j) appears twice: the original text, and the text as substituted by s.44(3) of the Digital Personal Data Protection Act 2023, in force from 13 November 2025 (G.S.R. 843(E)).

## Made by judgment

| File | What it is |
| --- | --- |
| `data/hand/responses_coded.csv` | First-pass reply coding, unchanged, with notes |
| `data/hand/second_coding.csv` | Blind second coding of every reply |
| `data/hand/coding_adjudicated.csv` | Each settled disagreement, with its basis |
| `data/hand/match_fixes.csv` | Messages matched by reading them during the audit |
| `data/hand/misfiled_replies.csv` | Copies of a reply filed under another application, keyed by application and document checksum. The Mandya letter counts under KA-044. |
| `data/hand/manual_corrections.csv` | Corrections and flags, each with its source |
| `data/hand/phone_calls.csv` | Office calls from RA notes |
| `data/hand/refusal_reasons.csv` | One row per refusal ground: sections cited, reason codes, the office's words verbatim with a translation, file and page, appeal particulars. Extracted, then checked blind against the documents; not yet checked by a person. See `docs/coding.md` |
| `data/hand/requests.csv` | What each letter version asked for, element by element, quoting the letter. The quotes are checked against both arms' templates, pinned in `data/letters.csv` |
| `data/hand/replies.csv`, `source_links.csv`, `reply_items.csv` | Item-level reply coding: one row per office reply, per document linked to a reply, and per reply × requested element, with page citations. So far only the worked examples for issue #8 and four recovered replies. See `docs/coding.md` |
| `data/hand/archive_members.csv` | Each file inside a pinned zip archive: the archive's checksum, the member's name and its own checksum and size. KA-060's office emailed its reply as a zip; the zip is pinned, and its members are cited through it |
| `raw_snapshots/2026-12-02/overrides.csv` (Drive) | 45 manual matches (25 at the 29 October freeze); its notes hold contact details, so it stays out of git |

## A one-off check against the email tracker

On 30 October 2026 the rebuild was compared with the email tracker's output for the data date, application by application. The rebuild is a separate R implementation, so a difference needs an explanation: an error in one of them, or timing. It shares the tracker's matching rules, so agreement alone does not prove those rules right, and the rules were audited separately below. Nothing in this repository reads tracker output, and the comparison is not rerun.

Ten of 1,665 applications differed:

| Applications | Why |
| --- | --- |
| KA-150, TN-509, TN-513, TN-592 | The number cell says no number was issued or the attempt failed. The tracker counted any text as filed, which is why it reported 1,000 |
| TN-289, TN-900 | Dates held for attempts that were never filed |
| KA-154, TN-492 | Notices that arrived on the data date after the tracker ran at 09:10 UTC |
| KA-047, MH-053 | Unmatched office mail, read and matched by hand. Both replies were already counted |

## Audit of the matching

The counts in this section are for the 29 October freeze.

- **What was matched:** 961 of the 2,029 messages are about applications. The rest are OTPs, payment-processing notices, system mail and our own sent mail.
- **Unmatched mail after the fixes:** 120 Telangana acknowledgments, 2 acknowledgments for repeat filings with one office (KA-167, TN-971), and 1 junk email. Telangana's mail carries no number, and only 123 of its 218 filed sheet rows record the filing time needed to match it. That is 23 more acknowledgments than the 97 Telangana filings without one, so some are repeat submissions or attempts not on the sheets. We cannot tell which.
- **Low-confidence matches:** 5, made on office words, usually with a date. All 5 have a reply PDF, and the offices in the replies were compared by eye with the assigned offices. For 4 of them this match is the first response, and the robustness table reports the letter effect treating those 4 as no response.
- **Filing dates:** the portal's date where an acknowledgment exists (696), otherwise the RA sheet (300). Among the 574 acknowledgments that print a filing date, 564 agree with the sheet within a day. The exceptions are 8 Maharashtra filings at 6 days, probably because payment followed later; KA-025 at 3 days, a repeat filing; and TN-308 at 40 days, probably a typing error. Telangana acknowledgments cannot test this, because they are matched using the sheet's own time.
- **Repeat filings with one office:** KA-025, KA-062, KA-152, KA-167, TN-971.
- **Missing inbox:** 158 Tamil Nadu filings have no acknowledgment, yet they get a portal notice, transfer or fee demand at about the same rate as those that do (6 of 158, 18 of 367). There is no sign of a fourth inbox, though these small counts cannot rule one out.

## What is still missing

- **Telangana outcomes.** Its portal sends no status emails. We use saved status pages where available. Some filings have no saved page or return no record, so we may miss replies left only on the portal.
- **Delhi and Maharashtra portal replies.** No status notices reach the inboxes, so only replies that offices email, or that RAs download, are seen.
- **Replies not downloaded.** See "Notice, no PDF" in the note. The portal says these were answered, but no document is on file.
- **Postal replies.** They appear only once an RA uploads them, and arrival is not logged.
- **Spam from before the collector.** The collector started on 27 September, and Gmail deletes spam after 30 days, so spam from before 28 August would be gone. Filing started on 26 August, so the exposure is small.
- **Documents that need a look:** TN-276 claims a hardcopy was posted, but none is on file. KA-033 has no cover letter tying it to the application. KA-137's register seems to be missing rows 1 to 6. MH-022 has no letter, so its date is its arrival on the portal. The dates for DL-009 and KA-020 come from the email, since their letters are undated.

## Privacy

Registration numbers, PIO contacts, filer names and addresses stay out of git. Parsed emails and sheets go to `data/private/`, which is gitignored. `scripts/check_privacy.R` fails if git would publish an email, a phone number, a registration number or a filled personal column. It also checks any terms in a local, gitignored `.private_terms` file, so filer names can be checked without being published. It runs in `make check`, in CI and, after `make hooks`, before every push.

The research compendium is intended for public release. Private originals remain outside Git, and interim results are identified as such. Office names appear because they are public.

## The 2 December 2026 freeze

The data date moved from 29 October to 2 December 2026. Nothing about the matching changed; the inputs grew.

- **Before the freeze,** `make verify-raw` against the 29 October manifest found all 1,473 pinned files with matching checksums. That manifest is in git history at commit `cf183b9`.
- **RA sheets** were copied from the hourly Drive mirror on 2 December: one sheet exported at 10:14 UTC that day, the other on 30 November, with no edit after either export. The RA2 and RA4 sheet has a new `Status Check` tab, a worklist of status checks rather than filings. It was added to the tracker's ignore list, and the frozen `ra_sheet_rules.csv` was corrected to match before the manifest was written. Running `freeze_inputs.R` with the current tracker configuration reproduces it.
- **`RTI Status/`**, the RAs' portal status pages, is now pinned. Since 3 December the pipeline reads them (see below).
- **Overrides** grew from 25 to 45. Two change filing records from before 29 October: KA-167 and TN-971 were each filed twice with the same office. The earlier acknowledgment is now matched, and the first filing date is used, as for KA-062.
- **Filed** now also counts an application the portal disposed of, returned or rejected, since a portal cannot decide an application it never registered. This adds KA-150, which the portal rejected under a registration number although the RA sheet records none. Filed applications: 997.
- **Documents recovered from WhatsApp:** the team's WhatsApp group held 109 shared files. 74 were byte-identical to files on Drive. 16 more were not in the shared folder: 2 (DL-042's 14 October memo and KA-018's letter) had been uploaded to an RA's personal Drive, and one MH-053 file held a page already in the folder. They were copied unchanged into `rti responses/whatsapp/` and `RTI Status/`, named by application and the date shared:
  - letters for MH-002, KA-084, KA-174, KA-018, TN-260 and TN-281, none of which had any document in the shared folder;
  - further letters for DL-042, MH-053 and TN-276;
  - TG-251's status screenshot.

  The rest were copies of documents already on Drive, a postal receipt and an email screenshot. Six applications gained a coded reply; two of them (TN-260, TN-281) had been counted as no response, and the other four already counted as responses from portal emails or an RA note. TN-276's posted letter replaced its portal remark.
- **Replies:** 93 more were coded in the same way as the first 104 (see `docs/design.md`). Seven files turned out not to be replies, and two portal pages show an office decision whose document is not yet downloaded (KA-050, MH-024).

## The 3 December 2026 audit

An audit against a full download of the Drive folder on 3 December found the archive complete and the rebuild reproducible, and corrected several measurements. All corrections are rows in source tables that cite the document they rest on; none is a special case in code.

- **Re-pinned.** All 2,106 pinned files were present with identical content, but `make verify-raw` failed for 112 reply documents on a web download of the Drive. They had not moved. Their Drive titles contain `/`, spaces or brackets (for example `Response_DL-006_14/10/2026`), which Google Drive for desktop writes as `Response_DL-006_14 10 2026.pdf` and a web download as `Response_DL-006_14_10_2026.pdf`, so a path pinned on one machine was missing on the other. `write_manifest.R` was rerun on the download: the manifest now pins 2,148 files. The 42 additions are 35 Karnataka status pages and 5 Karnataka replies saved on 1 and 2 December, and 2 email batches of 3 December one-time-password mails, which fall after the data date. Every file pinned before is still pinned with the same checksum. A rebuild from the old pins, reached by content, reproduced every derived file byte for byte before the re-pin.
- **Portable keys (3 December).** `hash_path` now hashes a normalized path: lower case, any run of characters other than letters, digits, `.` and `-` becomes `_` within each folder or file name, with no `_` beside a dot or at either end. Both clients' names give the same key. The manifest was re-keyed for the same 2,148 files with unchanged checksums, mapped one to one to the files on Drive (2,036 by path, 107 by the earlier key of the client's name, 5 by content). `make verify-raw` passes by path on Google Drive for desktop. The web download omits the PDF suffix on one reply. Its PDF header identifies the format so that both names resolve to the existing pin. A collision between normalized paths stops verification.
- **Status pages are read.** A new rebuild stage, `scripts/read_status_pages.R`, reads every page in `RTI Status/` by its text layer or by OCR into `data/derived/status_pages.csv`: the portal status, the action date and the office's remark, with contact details redacted. Pages the reader cannot classify are read by eye and recorded in `data/hand/status_page_reads.csv` (5 pages); the stage stops if any page is left unread. Telangana's portal stamps its automatic deemed refusal at 23:00 on day 31; on 138 pages where both the badge and the stamps are legible the stamp always agrees, so 16 pages with an illegible badge are read by the stamp. `build_status.R` treats a disposal, return, rejection, transfer or fee demand on a page like the matching portal email.
- **Unpaid fees.** Seven Telangana pages show the application fee was never paid, so the portal never sent the application to an officer. These applications are not counted as filed: 990 filed applications, not 997.
- **What an email is.** `data/hand/event_kinds.csv` records emails whose content contradicts their template: KA-061's portal "returned" notice was the closure of a s.6(3) transfer, MH-005's office email of 24 October delivered the transfer letter, and the letter emailed on 26 October forwarded the same MH-005 application again under a new reference (confirmed by the RA).
- **Replies from other offices.** `data/hand/later_replies.csv` holds replies from the office an application was transferred to (MH-005, TN-926). The application's reply and information dates are the earliest from any office.

## After the audit (17 December 2026)

- **DL-035's fee demand.** The RA saved the portal's Action History on 3 December, after the freeze. It shows the fee was demanded on 17 November, day 22, before the data date. That one page was added to `data/raw_manifest.csv` by hand, not by `scripts/write_manifest.R`, so files that arrived after the freeze stay unpinned. The template reader cannot read this layout, so the date is recorded by eye in `data/hand/status_page_reads.csv`. Delhi applications with any response by day 30 go from 29 to 30 of 44, and outside Telangana from 25.4% to 25.5%. DL-035 got the legal letter, so the letter's estimated effect on any response outside Telangana moves from 4.3 to 5.6 points (SE 6.8).
- **Status page names.** The page name written into `data/derived/status_pages.csv` is the file name in the portable form used for path keys, keeping its case, so both Drive clients write the same derived file. None of the 319 pages pinned on 2 December changes name.
- **TN-926's route.** Portal pages saved on 3 December show Transport sending the application to Home on 21 October, then Home and Transport passing it back and forth four more times on 17 and 24 November, each under a new number. None shows the Collector. TNSTC Coimbatore's letter says the petition came from the District Collector's office on 23 October, so its reply stays TN-926's reply, and the note in `data/hand/later_replies.csv` says the Collector step rests on that letter. No day-30 count changes: the reply came on day 35.

## The 19 December 2026 freeze

The data date moved from 2 December to 19 December 2026. The matching rules did not change.

- **RA sheets** come from the hourly Drive mirror's copy of 19 December, 09:07. Their tabs and counting rules are the same as on 2 December. Postal filings, which began in December, are left out: this freeze covers online filings only.
- **Pins.** `write_manifest.R` was rerun on 20 December and pins 2,481 files. Every file pinned on 2 December is still pinned with the same checksum, except the 2 December RA sheet copies, which this freeze replaces. No pinned file was saved on Drive after the sheet copy. Emails after the data date are dropped by `parse_emails.R` as before.
- **Filed applications** stay at 990; no online filing was added between the freezes.
- **Five status pages read by eye** (`data/hand/status_page_reads.csv`). Three Telangana pages show "No record found" for the number entered. Two Tamil Nadu pages ask the applicant to upload the letter again because the office could not open the attachment. Neither counts as a response.
- **Replies.** A third coding round (see `docs/design.md`) coded 30 replies to 27 applications, saved between the freezes. 22 applications have their first coded reply. Transferee replies for TN-663, TN-944, MH-018 and MH-029 are in `data/hand/later_replies.csv`. KA-153's branch letter of 25 October is now its first reply. Five more files are not replies: forwarding-only pages (TN-162, MH-039, MH-059) and receipt-only pages (TN-644, TN-1020).
- **What moved.** Outside Telangana, any response by day 30 goes from 25.5% to 27.1% and information supplied from 12.5% to 13.2%. Coded applications go from 215 to 237, and full replies from 38 to 42.

## A new data date

1. Update `raw_freeze` and `as_of` in `scripts/00_config.R`.
2. Copy the RA sheets for that date, and set `RTI_SHEETS_COPY` to the copy. Run `scripts/freeze_inputs.R`, which writes the dated Drive folder. It refuses to overwrite a freeze.
3. Run `scripts/write_manifest.R` to pin the originals.
4. If a new batch was drawn, add its assignment list to `data/upstream.csv`.
5. `make rebuild`, code any new replies by hand, then revisit the counts checked in `scripts/01_prepare_data.R` and `tests/`. `make rebuild` ends by writing `data/derived/build_stamp.csv`: the freeze and data date it read, and the MD5 of the manifest, the other rebuild inputs in git, and every derived file it wrote. The analysis stops if any of these differs from what `scripts/00_config.R` and the files now hold, so a freeze or manifest updated without a rebuild, or a derived file edited by hand, cannot reach the paper. Code is not stamped: after changing a stage script, rerun `make rebuild` and check that the derived files are unchanged or deliberately changed.
