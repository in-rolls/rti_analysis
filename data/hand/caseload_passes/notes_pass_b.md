# Caseload pass B: working notes (20 Dec 2026)

## Batch c1

# Caseload extraction notes, pass B (2026-12-20)

## DL-019-R1 (Form B)
Monthly table Aug 2025 to Jul 2026 on p.2: received and transferred per month, summed to 87 and 24. Disposed column says "Within 30 days" for every month with no count; read as all 87 disposed within 30 days. No pending or rejected figure. Page 2 bottom partly shadowed, but the table is legible.

## DL-022-R1 (Form C)
One-page letter with a totals table for 01.08.2025 to 31.07.2026: received 161, transferred 38. Also fees and first appeals (6 received, 1 partly allowed). No disposed, rejected or pending figures.

## KA-008-R1 (Form A)
Register on pp.2-9, 27 entries, all received 5 Aug 2025 to 21 Jul 2026. Columns 14-16 (provided within 30 days, full/part, rejected) mark all but entry 8 as provided in full; entry 8 transferred. The "transfer application" date column repeats the disposal date for most entries and the transfer-authority column is filled for several supplied entries, so outcome is read from columns 14-16. Entry 26's disposal year is printed 2027 (probably 2026), recorded as printed. Pp.10-11 are the Section 25 Form I/II for Apr 2025-Mar 2026 (28 received, 28 disposed within time, nil pending); not used (register only).

## KA-024-R1 (Form A)
Typed extract on p.2 lists 7 applications, 14 Aug 2025 to 15 Jun 2026, with two dates each ("date of receipts" and "date of application received"); the second is used as received_on. Pp.3-4 are scans of the handwritten register (serials 8-11 of the 2025-26 numbering and 01-03 of 2026-27), the same 7 applications, so not transcribed twice. One transferred u/s 6(3), six supplied. Pp.5-6 are the Section 25 Forms I/II for 2025-26 (11 received, 11 disposed within limit, 0 pending); not used.

## KA-034-R1 (Form A)
Format A on p.2 lists 2 applications (1 Apr 2026 and 27 Jul 2026, both received online from another department's PIO), both provided in full within 30 days. Format B on p.3 agrees (applications only in April and July 2026, "within days", 0 rejected, 0 transferred). The "Format C" on p.4 is headed "Appeals received" and is zero for every month; it is about appeals, not applications.

## KA-057-R1 (Form A)
Portal status page (letter) says the scanned register of the office is enclosed. Enclosure pp.1-6 is a handwritten register with the names side blanked; columns kept are application date, receipt date, fee (IPO) details, outward number and dispatch date. No serial numbers are visible, so entries are numbered by position. 30 entries: 29 received 8 Aug 2025 to 18 Jun 2026, plus one received 2 Sep 2026 (outside). The register records only dispatch, so every outcome is `disposed`; no rejection, transfer or pending column. Three entries have dates that conflict (p2-2 receipt 29/12/2025 but dispatch 28/8/2025; p3-6 receipt 5/5/2026 but dispatch 29/1/2026; p3-7 receipt 16/3/2026 but dispatch 5/3/2026); recorded as printed and marked partly legible, so they do not count toward disposed_30.

## MH-015-R1 (Form A)
Pp.2-3 are a typed list headed "RTI applications received 01.08.2025 to 31.07.2026" (18 rows, serials as printed). It has no column headings, no disposal date and no outcome, so every outcome is `unknown` and disposed_30 cannot be counted. Two date columns per row; the second is taken as receipt because it is on or after the first in most rows. For serials 1087-1094 the second date runs 30.09.2026, 30.09.2027 ... 30.09.2033 (a spreadsheet fill error), so receipt is left blank; the letter date for all of them is 23.09.2025, so they are evidently in the period but count as `unknown`. Rows 397 and 496 are a first appeal and a PIO's clarification on it, not applications; 590 and 599 are one transferred-in application received 24.08.2026 (outside). Pp.4-13 are strips of a handwritten inward register (the "inward-outward file" the letter mentions; about 17 dated inward entries Sep 2025 to Jul 2026, with requester and subject only, some of them PIO-designation orders and appeals). They overlap the typed list in part and have no disposal data, so they are not transcribed as entries. P.14 is the state RTI portal status report for 01/08/2025-31/07/2026: 1 online receipt, 1 transferred to another authority, 0 disposed, 0 pending (portal applications only).

## MH-023-R1 (Form A)
Letter (1 p.) sends the information by email; the enclosure (14 pp., typed, with a text layer checked against the page images) is the State Information Commission Pune bench's list of information applications, headed "list of appeals 01.08.2025 to 31.07.2026" but with columns for information application number, BPL, online number, applicant, application date, date received by the PIO and date of reply. 624 rows: serials 1-607 (221 and 222 printed twice) plus 15 rows listed under "from 1 August 2026" (received 3-6 Aug 2026, outside). received_on is the PIO-receipt date; outcome is `disposed` where a reply date is printed (the list gives no disposition). Many typing errors in years: 18 receipt dates carry impossible years (2027-2034, a fill error, e.g. serials 545-553), left blank so in_period is `unknown`; 36 reply dates precede receipt as printed (mostly January 2026 replies typed as 2025), kept as printed and marked partly legible, so they fall out of disposed_30. Serial 202 was "not received"; 74, 75 and 522 have no usable reply date.

## MH-036-R1 (Form A)
SARTHI head office (establishment PIO). Letter p.1; pp.2-9 are photocopies of the handwritten "central outward register under the RTI Act" (columns: outward no., application-received date, addressee [blanked], date sent, subject). 2025 serials 05-17, then 2026 serials 01-27; 40 entries. received_on is the application-received column; disposed_on is the date sent; outcome `disposed` because the register gives no disposition. A footnote says a dash in the received column means the application was registered by another PIO of the institute, so 16 entries have no receipt date (in_period `unknown`). 10 entries are appeal notices or decisions, a s.19 notice and a s.4(1)(b) certification, not applications (noted; outcome `unknown`). Several day/month readings are uncertain (marked partly). Pp.10-14 are the 2025 annual report (calendar 2025: 61 applications received, 61 replied within 30 days, 0 pending); not used.

## MH-036-R2 (Form A)
SARTHI agriculture division. Letter (enclosure p.1, and the same letter as the separate 1-page file) says the division received 7 RTI applications between 1/8/2025 and 31/7/2026 and supplied information. Register copy pp.2-3: serial, date, sender (names visible, not transcribed), subject; facing page gives inward number/date (blurred) and action taken, bracketed across pairs of entries. Entries 1-6 are dated 2 and 8 Dec 2025; entry 7 is cut off at the foot of p.2 so its date is unreadable. Disposal dates are read from the action column (2 Jan 2026, 23 Dec 2025, 10 Dec 2025, 11 Mar 2026) and are uncertain. Letter's count of 7 matches the register.

## MH-036-R3 (Form A)
SARTHI accounts branch. Letter p.1 encloses copies of its RTI register (pp.2-3, handwritten, rotated): columns application date, applicant (not transcribed), subject, date of completed action with outward number. 2025-26 page has 5 entries (Aug 2025 to Feb 2026), 2026-27 page has 4 (May to Aug 2026; the last is outside the period). Serial numbers restart on each page, so entry_no repeats across pages 2 and 3. Register gives the application date, used as received_on (entries 3-4 carry a separate "received 1/12/25", used instead). Outcome `disposed` (no disposition recorded). Several digits uncertain.

## MH-036-R4 (Form A)
SARTHI social justice division. Letter p.1 encloses its "register of applications received under RTI" (4 pp.). P.2 is a typed table of 5 applications (inward number and date, received date, form of information, fee); dates received 24 Feb, 23 Mar, 9 Apr, 24 Aug and 3 Nov 2026, so 3 in the period. It has no disposal date; pp.3-5 are a handwritten 2026-27 log of applicants collecting information, used to give disposal dates where the applicant matches. All entries `supplied` (the table is headed "details of information supplied").

## MH-064-R1 (Form A)
Rural water supply division, Dhule Zilla Parishad. Letter says RTI applications and information for 1/8/2025-31/7/2026 are supplied as PDF; enclosure is 30 photographed spreads of the handwritten RTI inward register (serials 52-82 for 2025, then a new series 01-46 from Jan 2026; p.13 blank). received_on = first date column ("date of letter received"); disposal read from the completion column. Many entries were only forwarded internally to a sub-division, and the register's weekly summaries count those as still pending, so they are coded `unknown` with no disposal date. Initialled review dates in the completion column are not treated as disposals. Two struck-out lines are not counted; serial 61 appears twice.

## Batch c2

# Caseload extraction, pass B (claude-opus-5-5, 2026-12-20)

## DL-009-R10 (CDMO East)
Annexure A (pp2-3) lists 52 applications received 04-08-2025 to 30-07-2026, all in period; 51 marked "disposed", 1 transferred back to PIO DHS. No disposal dates, so disposed_30 not derivable; rejections not distinguished. Entries 20-25 carry dates printed as spreadsheet serial numbers (e.g. 45983), converted to dates. Annexure B (pp4-7) is quarterly report sheets (Jul-Sep 2025 to Jul-Sep 2026: direct/indirect counts, transfers, fees); not register, not used.

## DL-009-R11 (CDMO North-West)
Letter p1 says no register is maintained and gives a Format C line: received 44, disposed within 30 days 31, rejected 0, transferred 13, pending 0. No total disposed and no period printed (taken as requested period). 31+0+13+0 = 44. Pp2-5 quarterly report sheets (Apr 2025-Mar 2026) not used; pp6-7 transfer letter and application copy.

## DL-009-R12 (DGHS AAMC Cell)
One quarterly sheet: Apr 2025-Mar 2026 by quarter (received 13/19/37/6 = 75, disposed 12/17/40/6 = 75), then NIL rows for "1st Quarter-2026" and July 2026. Recorded for Apr 2025-Jul 2026 (in_period_only = no) because the Jul-Sep 2025 quarter includes July 2025. Transfer column blank for 2025-26 quarters. "1st Quarter-2026" read as Apr-Jun 2026 (the 4th quarter already covers Jan-Mar 2026).

## DL-009-R13 (DGHS School Health Scheme)
Annexure II register pages (rotated scans): 2025 register serials 14-25 (Aug-Nov 2025) and 2026 register serials 1-2 (Feb, May 2026). All 14 furnished fully, all within 30 days; rejection columns empty, so rejected counted 0. Adds up.

## DL-009-R3 (DGHS PHW-IV)
Annexure A (pp2-3) lists 46 applications 04-08-2025 to 23-06-2026 with receipt and disposal dates. 31 disposed, 1 rejected (duplicate), 5 transferred, 9 marked "duplicate application" with no disposal (outcome unknown): does not add up by 9. Four disposal dates are malformed (one before receipt, one in 2027, two with 3-digit years) and left blank. Within 30 days: 24 of 33 with both dates.

## DL-009-R4 (DGHS State Tobacco Control Cell)
Letter pp1-2 gives Format A fields for 4 applications, one received 16/06/2025 (outside period). In period: 3 received, 2 supplied (1 within 30 days), 1 transferred. The quarterly report sheets (pp3-6) name other applications in Jul-Dec 2025 that are not in the Format A list, so the list looks incomplete; register count kept as counted. Pp7-8 transfer letter and application copy.

## DL-009-R5 (CDMO South-West)
Letter encloses five quarterly report sheets (Jul-Sep 2025 to Jul-Sep 2026) with direct/indirect receipts, appeals forwarded and transfers. Recorded the four quarters Jul 2025-Jun 2026 (received 88, transferred 8; in_period_only = no) as the closest 12 months; the Jul-Sep 2026 sheet would add 29 and 3. No disposal or pending figures. Several sheets are rotated scans, all legible.

## DL-009-R6 (DGHS HQ RTI branch)
Single-page letter, Format C for 01-08-2025 to 31-07-2026: received 748, disposed within 30 days 731, transferred u/s 6(3) 621, rejected "-", pending as on date 17. Measures overlap (731+621+17 > 748), so adds_up is na rather than computed. The Section 25 return figures on the same page are not used.

## DL-009-R7 (CDMO North)
The covering letter lists only the copies of our application; the 23-page enclosure is the inward register, rotated scans. Pp1-19: handwritten register, serials 41/25 to 105/26 (31/7/25 to 28/3/26), with month headings, quarterly tallies and a single "Central District" entry (p19, month digit overwritten). Pp20-23: a second register with ruled columns (PUC date, initial receipt, disposal), serials 1-23, Mar-Jul 2026. Received counted 88 of 89 entries; 83 disposed ("reply sent"), 3 transferred, 2 without reply. 63 of 83 within 30 days. Two disposal dates in the second register precede the PUC date (serials 6, 7), left blank. Several receipt days are partly legible (flagged). Struck-through rows were not counted.

## DL-009-R8 (Delhi State NTEP)
Annexure I lists 4 applications (13.01.26 to 08.04.26): 3 provided in full, 1 rejected, all within 30 days. The quarterly reports in Annexures II-V agree (0 in Oct-Dec 2025, 2 in Jan-Mar 2026, 2 in Apr-Jun 2026). The PDF text layer is garbage OCR; read from images.

## DL-009-R9 (DGHS Central Procurement Agency)
Letter says the register is kept but encloses only quarterly report tables (Apr 2025 to Sep 2026). Recorded the four quarters Jul 2025-Jun 2026: received 25 (all indirect), transfers NIL. No disposal figures.

## DL-035-R1 (Pr. District & Sessions Judge, New Delhi)
Letter refuses Formats A-C and encloses 5 CIC quarterly return screenshots (rotated, faint but legible). Recorded four quarters Jul 2025-Jun 2026 (in_period_only = no): received 176 (incl. 45 received by transfer), replied 97, rejected 51, transferred 23, pending 9 at end June 2026. Each quarter reconciles with opening and closing balances; the overall sum exceeds received by the opening balance of 4. No 30-day figure.

## DL-037-R1 (Pt. Madan Mohan Malaviya Hospital)
Format C split online/physical: received 21, within 30 days 12, rejected 4, transferred NIL, pending 2. 3 applications unaccounted for (likely disposed after 30 days); no total disposed. Text layer matches the image.

## DL-038-R1 (Rao Tula Ram Memorial Hospital)
Monthly counts Aug 2025-Jul 2026 (labelled Format C but monthly, coded B): 40 received, all disposed within 30 days, none rejected, none pending. Transfers not mentioned.

## KA-019-R1 (NWKRTC Mechanical Department)
Register extract pp3-6 (rotated, Kannada headings: received date, reply date, 6(3) transfer, letter no., remarks). 19 entries from 24/07/2025 to 07/07/2026, 16 in period: 14 replied (12 within 30 days), 2 transferred out. Several dates partly legible (flagged). The left margin "6/3" seems to mark applications received by transfer; for serial 02 the direction of transfer is unclear (coded disposed). Pp7-17: FY 2025-26 yearly report forms, mostly blank; not used.

## KA-041-R1 (DIET Chitradurga)
Format A table on letter p1 (rotated): 7 applications, 3 transferred and 4 supplied. Three reply dates have impossible years and were left blank, so disposed_30 = 4 rests on entries 1-4 only. P2 yearly summary (Kannada) gives 3 received in 2025-26, which disagrees with the list; not used. The email body carries no figures.

## KA-067-R1 (Arbitration and Conciliation Centre, Bengaluru)
Format A table (71094161 pp1-3) with 16 entries, 15 in period: 4 supplied, 3 rejected, 4 returned to applicant (coded rejected), 4 transferred; all dated replies within 30 days. The letter's Format C (16, 8 disposed, 4 returned, rejected Nil, 4 transferred, pending Nil) counts the 24.07.2025 entry and folds rejections into disposed; its header misprints the period as 01.08.2026. Annual report pages not used.

## KA-069-R2 (Joint Director of Horticulture, ZP Dharwad)
Covering letter plus 14 pages of Form I/II/III yearly report sheets from subordinate units; no register. Summed the five SPIO Form I sheets with figures (49 received, 49 disposed, 48 in time, 0 denied, 0 pending); four cover FY 2025-26 to March 2026 and Navalgund runs to 31-07-2026, so in_period_only=no. Scans are dark and folded; p5 and p10 read after contrast enhancement.

## KA-073-R1 (District Industries Centre, Ballari)
Handwritten Kannada/English register, scans rotated (pp2-5). 9 entries Aug 2025 to Jul 2026; 4 with the s.6(3) column filled (transferred), 5 replied; all replies within 30 days. No disposition column, so rejected not_given. The scanned register page numbers skip 46-47 and 52-53, so the list may be incomplete. Entry 2's receipt month is overwritten; read as November from the fee date and sequence.
