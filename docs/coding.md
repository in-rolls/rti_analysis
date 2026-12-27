# Coding replies and refusals

This file holds the rules for coding reply documents and refusal reasons, and the checks that protect against misreading. `design.md` has the disposition rules and `data.md` the provenance.

## Who coded and how

All three coding rounds, on 29 October, 2 December and 20 December 2026, used the same model for every role, each in a separate context:
- a first pass;
- a blind second pass;
- an adjudicator who saw the two codes only as A and B;
- a re-read of every reply coded full or as supplying the Section 25 return.

Model agreement is not accuracy. Two passes of one model can share the same errors. **No person has yet checked the codes** (see "Human check" below).

## Reply documents

- **Code the file, not the claim.** A letter that says "enclosed" when nothing is attached has supplied nothing.
- **Dates.** The date printed on the earliest letter to the applicant. If the printed day is blank, use the handwritten date by the signature. A date before the filing date is re-read: DL-041's "17/10" is 17 November, since the letter cites receipt on 27 October.
- **Portal status pages.**
  - **The office acted:** a page that records an action toward the applicant (a transfer, a return, a rejection, or a disposal with a reply or remark) is a reply. It is dated by the action date the page shows, and the remark is coded like a letter.
  - **No action:** a page showing only receipt, forwarding to the PIO, or "under process" is not a reply.
  - **Disposal without the document:** if the page shows a disposal but neither the reply text nor the document, it is recorded as a portal reply not yet coded (`add_portal_reply` in `data/hand/manual_corrections.csv`).
  - **Reading them.** The pages in `RTI Status/` are read by `scripts/read_status_pages.R`; a page it cannot classify is read by eye and recorded in `data/hand/status_page_reads.csv` with what it shows. A page saying the application fee was never paid means the application is not counted as filed.
- **Emails that are not what their template says** are recorded in `data/hand/event_kinds.csv`, with the reading that settles it: a transfer letter sent as an office email is a transfer, and a letter about another filing is not an event for the application.
- **Replies from another office** after the coded reply, such as the office an application was transferred to, go in `data/hand/later_replies.csv`, one row per reply, with the same fields.
- **Clauses** count as cited only when the office relies on them, not when a letter mentions one to say it does not apply.
- **Devanagari clause letters** follow the Hindi text of the Act: (क) a, (ख) b, (ग) c, (घ) d, (ङ) e, (च) f, (छ) g, (ज) h, (झ) i, (ञ) j. Some Marathi letters use अ ब क ड for a b c d. Where the reading is uncertain, the printed form is kept in the notes and the row is marked for the human check.

## Several offices answering one application

Some departments split a request among branches, and each branch replies separately. DL-032 was answered by four branches of one department:
- two refused under s.2(f);
- one refused under s.8(1)(j) but gave period totals;
- one sent register pages.

Other cases so far: DL-009 (headquarters and district offices), MH-064 (two Zilla Parishad departments), and KA-154 (the office it was transferred to under s.6(3)).

Rules:
1. **The application is the unit** for response rates and treatment effects, because the letter was randomized by application. An application answered by four offices counts once.
2. **First response** is the earliest reply from any office.
3. **Information supplied:** if any office supplied information, the application is coded partial or full. It is full only if the replies together cover both the register request and the Section 25 return.
4. **Refusals are kept per reply:** each refusal ground is a row in `data/hand/refusal_reasons.csv`, tied to its file and page. An application counts as refused in part if any office refused any item.
5. **Refusal tables say what they count:** refusal grounds (a split application can contribute several) or applications (each counts once).

The one-row-per-application coding files keep the branch detail only in notes. The item tables below record it one reply at a time.

## What each reply supplied, item by item

Issue #8 asks, for each office reply, what came back for each thing the letter asked for, with the page that shows it. Four tables in `data/hand/` hold this. The reply-by-element rows are new to this analysis. They use the upstream application ID and assigned letter version. The register codes A, B, C, narrative and none correspond to the five levels of data granularity in the upstream study plan.

### What the letter asked for

The letter arm adds only a time-limit paragraph, so the requested items depend on the letter version alone. `data/hand/requests.csv` has one row per version × element: whether it was asked, offered as a fallback or not asked, the item number, and the letter's own words. The words are checked against both arms' templates, which are pinned in `data/letters.csv`.

| Version | Filed in | Register | Fallbacks | Return |
|---|---|---|---|---|
| `wave1-rti-information-v1` | Tamil Nadu | Item 1: Format A, fields (a) to (i), with indicative lists | Item 2: Format B counts. Item 3: Format C totals | Item 4 |
| `v3` | Telangana, Karnataka, Delhi | Item 1: Format A, fields (a) to (i) | Item 2: Format B, failing which Format C | Item 3 |
| `v4_mh150` | Maharashtra, wave 1 | Item 1: the same nine fields, no indicative lists | Item 2: "period totals suffice". No Format B, measures not listed | Item 3 |
| `v6_mh150` | Maharashtra, wave 2 | As v4, own office only | As v4, and subordinate divisions' registers if the office keeps none | Item 3 |

### The four tables

- **`replies.csv`:** one row per office reply, meaning one letter or portal remark and its enclosures. An application can have several, from branches or from the office it was transferred to. It records the office and its role (`original`, `branch` or `transferee`), the date, the medium, the enclosures the letter claims and the ones found, and `enclosure_missing`.
- **`source_links.csv`:** one row per document × reply. It holds the file's checksum (`md5`), its manifest key (`path_md5`) and its role (`letter`, `enclosure`, `status_page`, `email_body` or `duplicate`). It also records the pages and the basis for the link, meaning how we know the document belongs to this application. A file filed under another application's ID is linked here, with the reading that shows where it belongs. A file inside a pinned zip is cited by its own checksum and the zip's manifest key, and is listed in `data/hand/archive_members.csv`. An email body is cited by the pinned mail batch that holds the message.
- **`reply_items.csv`:** one row per reply × element. It records:
  - what came back (`status`);
  - for the register row, the form, the period, the offices covered and `coverage`;
  - whether a reader can get the number (`usable`), and the number itself when one is stated (`value`);
  - the year of a supplied return;
  - the office's words with a translation, and the provision it cited;
  - the source document and page, who coded it, and who checked it.
- **`requests.csv`:** described above.

The application-level summary is computed from these by `R/items.R`. Codes are never typed into it.

### Elements

| Element | Meaning |
|---|---|
| `register` | The register request as a whole. Its row carries `form`, period, offices and `coverage` |
| `received`, `disposed_30`, `rejected_clause`, `transferred`, `pending` | The five measures, in whatever form they came |
| `by_month`, `by_category`, `by_subject` | Format B breakdowns |
| `field_a` to `field_i` | Format A fields, coded only when entries were supplied |
| `sec25` | The most recent Section 25 annual return |

### Status values

| Status | Use |
|---|---|
| `supplied` | Given, in the document, on the page cited |
| `reported_zero` | The office states the number is zero, or that there were no applications. This is different from a blank |
| `not_held` | The office states the record does not exist or is not kept |
| `refused` | The office declines, with or without a reason. The refusal ground also goes in `refusal_reasons.csv` |
| `silent` | The reply does not mention the element |
| `inspection_offered`, `payment_offered` | Offered on inspection, or on payment of a further fee, instead of being sent |
| `referred_elsewhere` | Sent to a website, another office or a commission, without a s.6(3) transfer |
| `transferred_away` | The reply transfers the request under s.6(3) and supplies nothing itself |
| `enclosure_missing` | The letter says it is enclosed, but no file holds it |
| `unreadable` | Present, but a reader cannot make it out |
| `fallback_used` | Not given because the office used a form the letter accepted. For example, fields are not coded when only Format C totals came |
| `not_in_entries` | Entries were supplied but this field is absent from them. The letter asked only for what is recorded |
| `not_asked` | This letter version did not ask for it |

`usable` is `stated` (one number for the element is printed, and goes in `value`), `derivable` (it can be counted from legible, dated entries, or added up from numbers printed by month, quarter or office) or `no`. A phrase without a number, such as "disposed: within 30 days" or "yes", is `no`: a reply cannot count as full on a phrase. It is filled only on the five measures and the three breakdowns, and is `no` when the element was not sent. Other rows leave it blank. `coverage` on the register row is `full`, `part` (some months, some branches, or entries cut off) or `unknown`. It is left blank when no register content was sent, and then `form` is `none`.

Rules settled on the worked examples:
- **Counts by quarter** or by month are Format B. A single figure for the period is Format C.
- **When an office sends an accepted fallback form,** the elements of the more detailed forms are `fallback_used`, not `silent`. For example, the fields after Format C totals, or the breakdowns after Format A entries. When it sends nothing for the register, they take the status of the register row.
- **A Section 25 return counts as supplied** when it is the annual return or the returns for all four quarters of one year, with `return_year` set. A partial year, or quarterly sheets that are not the returns, is `supplied` with `return_year` blank, and the summary does not count it as the return.
- **"Not maintained in the form sought"** is `refused`, not `not_held`, because the letter accepted the register in whatever form the office keeps it. It matches `refusal_reasons.csv`, which counts it as a refusal (`not_held_in_form`). Elements covered by an accepted form the office did send are `fallback_used`. `not_held` is kept for an office that says the record itself does not exist.
- **A portal remark that only reports or repeats a letter we have** (for example "information sent by post") is not a separate reply. The status page is linked to that letter's reply as `status_page`. A remark that adds something, such as a fee demand or information of its own, stays its own portal reply.
- **A figure given only for a wider unit** (a whole department, when we wrote to one office in it) is `supplied` with `usable = no` for that measure.
- **A refusal that offers inspection instead** (copies refused, the record open to inspection) is `inspection_offered`, not `refused`. The provision cited stays in `provision`, and `refusal_reasons.csv` keeps the ground. `refused` is kept for replies that offer nothing.
- **A silent row cites the reply it is silent in:** the letter (or, without one, the email, status page or enclosure), its first page in `page`, and the pages read in the note. `not_asked` rows need no source.
- **A transferee's reply** covers the transferee's own register. It is `coverage = full` when it covers that office and the whole period, and the summary records the office in `offices_covered`.

### Full and partial, derived from the items

- **Something supplied:** any element of any reply is `supplied` or `reported_zero`.
- **Register core:** across the application's replies, `received` and `disposed_30` are both `stated` or `derivable`, and at least one supplied register has coverage `full` or `unknown`. Unknown coverage does not establish that the whole period was covered.
- **Full:** the register core holds, and the return is `supplied` for a full year or `not_held`.
- **Partial:** something was supplied, but not full.
- **Strict full,** for sensitivity: full, and every applicable element, including fallbacks, is covered by at least one reply. Accepted statuses are `supplied`, `reported_zero`, `fallback_used`, `not_in_entries` for fields requested as recorded, and `not_held` for the Section 25 return.

A field missing from Format A entries does not make a reply partial, because the letter asked for fields "as recorded". This replaces the rule in `design.md` for the applications coded so far. Under the older rule, any Format A, B or C counts as register information. Under this one, totals without the 30-day count do not. `scripts/10_summarize_items.R` reports every application whose disposition changes.

### Coding the items

1. **Code the documents, not the claim.** A cover letter's "enclosed" counts for nothing if the enclosure is not in a file. The element is then `enclosure_missing`, and the letter's page is cited.
2. **Cite a page for every row** except `not_asked`. Pages are counted in the PDF as stored, from 1.
3. **Read every page.** The measures can sit in an enclosure, in a table header or in a handwritten note.
4. **Several replies:** code each reply on its own. The summary combines them.
5. **Duplicates:** the same file under two names gets one `letter` or `enclosure` row and a `duplicate` row for each extra copy, so that every pinned file is accounted for.
6. **Quotes** follow the privacy rules for refusal passages, with names, addresses, phone numbers and registration numbers replaced by `[redacted]`.
7. **Who:** `coded_by` names the agent and session. `second_agree` is `yes`, `no` or blank for a single pass. `checked_by`, `checked_on` and `check_result` stay blank until a person has read the row against the document.

## Refusal reasons

`data/hand/refusal_reasons.csv` has one row per refusal ground:
- the application and ground number;
- kind: `refusal`, `clarification` (returned only to ask what is wanted), or `not_a_refusal` (on reading, nothing was refused);
- the scope and the items refused;
- the RTI Act sections cited, and any other authority (court judgment, circular, or rules under another law);
- reason codes;
- the office's words verbatim in the original language and script, with an English translation;
- the file and page;
- whether the letter gives the appeal particulars that s.7(8) requires when a request is rejected;
- confidence and notes.

### Reason codes

| Code | Meaning |
|---|---|
| `diversion_7_9` | Compiling or supplying would disproportionately divert resources, or the information is "voluminous" |
| `not_information_2f` | Not "information" under s.2(f); no duty to create, compile or collate; questions need not be answered |
| `not_held_in_form` | Not maintained in the requested form or format |
| `not_this_office` | Does not pertain to this office, without a s.6(3) transfer |
| `unclear_request` | Asks the applicant to specify or clarify |
| `no_public_interest` | No public interest, or asks why the applicant wants it |
| `one_subject` | One subject per application, or the request must be split |
| `exempt_personal_8_1_j` | Personal information or privacy |
| `exempt_fiduciary_8_1_e` | Fiduciary relationship |
| `exempt_other_8` | Another s.8(1) clause, or s.8(1) with no clause |
| `third_party_11` | Third-party information under s.11 |
| `inspection_only` | Offers inspection instead of copies |
| `referred_elsewhere` | Points to a website, another body, or a commission |
| `procedural` | Must refile offline or in person, or meet a formality |
| `no_reason_given` | Refuses or returns with no reason |
| `other` | Anything else, explained in the notes |

### Verbatim text in a public repository

- Only the reason passage is quoted.
- Personal names, addresses, phone numbers, email addresses and registration numbers are replaced with `[redacted]`.
- Every passage goes through `scripts/check_privacy.R` and a separate reading for names in Indian scripts, which the automated check cannot catch.

### Statutory text

`data/reference/rti_act_sections.csv` gives the text of each cited sub-clause from the official source, with the source address, retrieval date and checksum. Section 8(1)(j) has two versions: the original and the text as amended by s.44(3) of the Digital Personal Data Protection Act 2023. Each is marked with the date it took effect, and a letter is read against the version in force on its date. The paper describes what offices cited. It makes no finding that any refusal was lawful or unlawful.

## Office caseload figures

`data/hand/office_caseload.csv` has one row for every reply that sent register content (Format A, B or C): the numbers the office gave about its own RTI caseload. `data/hand/register_entries.csv` holds the entries transcribed from Format A registers, with dates and outcomes only. `data/hand/caseload_adjudication.csv` records each settled disagreement. The full extraction brief is in `docs/caseload_brief.md`.

- **Measures:** received, disposed, disposed within 30 days, rejected, transferred, and pending. For each, `_how` records how the figure was got: `stated` (printed by the office), `summed` (monthly or category figures added up), `counted` (Format A entries counted), `zero_stated` (a printed 0 or nil), or `not_given`.
- **Period:** our window is 1 August 2025 to 31 July 2026. If the figures cannot be cut to it, they are kept for the period they cover, with `in_period_only = no`. With quarterly figures, the quarters that best match the window are used. A Format A period runs from the first entry listed to the last.
- **Office:** the office's own row is preferred to district or department totals. A Section 25 return is used only when the reply gives no other figures. Returns linked instead of attached are in `data/derived/cic_quarterly_returns.csv`.
- **Office totals beat counts.** Where the office prints a total, that total is used, and the count of legible entries goes in the note. A count from a register with undated or illegible rows is a lower bound.
- **Disposed within 30 days, counted:** an in-period entry counts when both dates are recorded and disposal falls 0 to 30 days after receipt, whatever the outcome. Transfers count here, although `disposed` leaves them to `transferred`, so this figure can exceed `disposed`. An entry whose disposal is dated before its receipt does not count. For fully transcribed registers a test holds the figure equal to a count of `register_entries.csv`.
- **Opening balances:** offices often count applications carried in from before the window within disposed, so disposed (even disposed within 30 days) can exceed received. `adds_up` is recomputed as received = disposed + rejected + transferred + pending, so a carried-in balance shows as `no`.
- **Rejections:** a partial rejection that the office lists in its rejection column counts as rejected. Some offices also count rejections within disposed; each row's note says which.
- **Coding:** a first model pass covers every reply. A blind second pass has summaries for 91 of the 144 (see `data/hand/caseload_passes/README.md` for entry coverage), and the two passes' disagreements on figures and periods (147 fields) were settled at the page by an adjudicator. For the rest of the Format A registers, the first pass counted entries page by page instead of transcribing them (`entries` = `none` or `partial`). `confidence = low` marks registers too faint to recount. The RAs check these rows next.

## Checks against misreading

1. **Every refusal passage is re-read against its document** by a verifier that did not see the extraction. It confirms the quote word for word, checks the translation, and codes the kind, sections and reasons blind. Differences are settled from the document.
2. **Status pages are scanned for reply or remark text.** The 29 November status reader extracted only the status label. On 2 December a text scan found two portal replies it had missed:
   - DL-024: inspection only, 26 November.
   - DL-043: returned on 6 October as pertaining to Maharashtra.

   OCR can miss colored text, so status pages are to be read twice, like letters.
3. **Pipeline stops.** The run stops on a reply dated before its filing date and on a response attached to an application that was not filed.
4. **Human check (outstanding).** Research assistants who read Kannada, Tamil and Marathi check every refusal passage and a random sample of other replies and status pages against the documents. The error rate is reported. A group with a high rate is coded again.
5. **Mismatches with what the RAs report.** RA sheet notes and screenshots are not evidence, but where they disagree with the coding, the application goes on a review list.
