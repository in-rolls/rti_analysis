# Coding replies and refusals

This file holds the rules for coding reply documents and refusal reasons, and the checks that protect against misreading. `design.md` has the disposition rules and `data.md` the provenance.

## Who coded and how

Both coding rounds, on 29 October and 2 December 2026, used the same model for every role, each in a separate context:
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

The one-row-per-application coding files keep the branch detail only in notes. A response-level file with one row per reply is planned.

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

`make analysis` runs `scripts/09_summarize_refusals.R` on these coded passages. It keeps refusal grounds, splits multiple reason codes and statutory references, and counts each application once per reason or section across replies. For citation status, a named section on any ground counts as an explicit citation. An application counts as having no citation when all its grounds record `none`. A blank field leaves citation status unknown unless another ground records a section. The manuscript and companion exhibits include the same generated table. The case comparisons in the manuscript illustrate how a reason fits a requested item. They do not assign legal-validity scores to the remaining cases.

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

## Checks against misreading

1. **Every refusal passage is re-read against its document** by a verifier that did not see the extraction. It confirms the quote word for word, checks the translation, and codes the kind, sections and reasons blind. Differences are settled from the document.
2. **Status pages are scanned for reply or remark text.** The 29 November status reader extracted only the status label. On 2 December a text scan found two portal replies it had missed:
   - DL-024: inspection only, 26 November.
   - DL-043: returned on 6 October as pertaining to Maharashtra.

   OCR can miss colored text, so status pages are to be read twice, like letters.
3. **Pipeline stops.** The run stops on a reply dated before its filing date and on a response attached to an application that was not filed.
4. **Human check (outstanding).** Research assistants who read Kannada, Tamil and Marathi check every refusal passage and a random sample of other replies and status pages against the documents. The error rate is reported. A group with a high rate is coded again.
5. **Mismatches with what the RAs report.** RA sheet notes and screenshots are not evidence, but where they disagree with the coding, the application goes on a review list.
