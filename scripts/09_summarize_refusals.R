# Refusal reasons: what offices cite and say when they decline ----
## One row per refusal ground in data/hand/refusal_reasons.csv; see docs/coding.md.
## Counts are given two ways: refusal grounds, and applications (each counted once).

reasons <- readr::read_csv(
  here::here("data", "hand", "refusal_reasons.csv"),
  col_types = readr::cols(.default = "c"), na = ""
)
statute <- readr::read_csv(
  here::here("data", "reference", "rti_act_sections.csv"),
  col_types = readr::cols(.default = "c"), na = ""
)

## Only applications that are coded replies count
coded_ids <- rti$app_id[rti$coded == 1L]
stopifnot(
  all(reasons$app_id %in% coded_ids),
  all(reasons$kind %in% c("refusal", "clarification", "not_a_refusal")),
  !any(duplicated(paste(reasons$app_id, reasons$ground_no)))
)

refusals <- dplyr::filter(reasons, kind == "refusal") |>
  dplyr::left_join(dplyr::select(rti, app_id, state), by = "app_id")

escape_tex <- function(x) {
  x <- gsub("\\", "\\textbackslash{}", x, fixed = TRUE)
  x <- gsub("([&%$#_{}])", "\\\\\\1", x)
  x <- gsub("~", "\\textasciitilde{}", x, fixed = TRUE)
  x <- gsub("^", "\\textasciicircum{}", x, fixed = TRUE)
  x <- gsub("[“”]", "\"", x)
  x <- gsub("[‘’]", "'", x)
  gsub("—", "---", x)
}

# Table: reasons given ----
reason_labels <- c(
  diversion_7_9 = "Voluminous, or would divert resources (s.7(9) language)",
  not_held_in_form = "Not maintained in the form asked",
  not_information_2f = "Not ``information''; no duty to compile (s.2(f))",
  inspection_only = "Inspection offered instead of copies",
  exempt_personal_8_1_j = "Personal information (s.8(1)(j))",
  exempt_fiduciary_8_1_e = "Fiduciary relationship (s.8(1)(e))",
  exempt_other_8 = "Other or unspecified s.8(1) clause",
  third_party_11 = "Third-party information (s.11)",
  not_this_office = "Not this office, and not transferred",
  referred_elsewhere = "Referred to a website or another body",
  unclear_request = "Request unclear",
  no_public_interest = "No public interest, or asks why",
  one_subject = "One subject per application",
  procedural = "Refile, appear in person, or other formality",
  no_reason_given = "No reason given",
  other = "Other"
)

reason_long <- refusals |>
  dplyr::select(app_id, ground_no, reason_codes) |>
  tidyr::separate_rows(reason_codes, sep = ";") |>
  dplyr::mutate(reason_codes = stringr::str_trim(reason_codes)) |>
  dplyr::filter(reason_codes != "")
stopifnot(all(reason_long$reason_codes %in% names(reason_labels)))

reason_counts <- reason_long |>
  dplyr::group_by(reason_codes) |>
  dplyr::summarise(grounds = dplyr::n(), apps = dplyr::n_distinct(app_id), .groups = "drop") |>
  dplyr::arrange(dplyr::desc(apps), dplyr::desc(grounds))

n_ref_apps <- dplyr::n_distinct(refusals$app_id)
n_ref_grounds <- nrow(refusals)
appeal <- refusals |>
  dplyr::group_by(app_id) |>
  dplyr::summarise(
    given = dplyr::case_when(
      any(appeal_particulars == "yes") ~ "yes",
      any(appeal_particulars == "partial") ~ "partial",
      TRUE ~ "no"
    ),
    .groups = "drop"
  )
## An empty sections_cited means the coder did not record it; it is neither "none" nor a section.
## Counting it as either would hide it, and any() over NA returned NA, which printed a blank row.
cites_any <- refusals |>
  dplyr::group_by(app_id) |>
  dplyr::summarise(
    cites = any(!is.na(sections_cited) & sections_cited != "none"),
    unrecorded = all(is.na(sections_cited)),
    .groups = "drop"
  )

## Where refusals sit among all applications past day 30, so the reasons have a denominator
past30_ids <- rti$app_id[rti$past30 == 1L]
n_past30 <- length(past30_ids)
n_silent <- sum(rti$past30 == 1L & rti$outcome == "No response")
n_ref_past30 <- sum(unique(refusals$app_id) %in% past30_ids)
denied_ids <- rti$app_id[rti$coded == 1L & rti$disposition %in% "denied"]
## A row of another kind (clarification, not_a_refusal) is no ground for a denial
denied_no_ground <- setdiff(denied_ids, refusals$app_id)
if (length(denied_no_ground) > 0) {
  message(
    "Coded as denied but no refusal ground in refusal_reasons.csv: ",
    paste(sort(denied_no_ground), collapse = ", ")
  )
}

pct <- function(k, n) sprintf("%.0f", 100 * k / n)
body <- c(
  format_table_panel("Applications past day 30 (\\% of them)", 4),
  format_table_row("All past day 30", "", format_count(n_past30), "100"),
  format_table_row(
    "No office action yet (nonresponse, incl. deemed refusal)", "",
    format_count(n_silent), pct(n_silent, n_past30)
  ),
  format_table_row("Refused some or all of the request", "", format_count(n_ref_past30), pct(n_ref_past30, n_past30)),
  format_table_panel(
    sprintf("Reason given (\\%% of the %d refusing applications; a refusal can give several)", n_ref_apps), 4
  ),
  purrr::pmap_chr(reason_counts, function(reason_codes, grounds, apps) {
    format_table_row(
      reason_labels[[reason_codes]], format_count(grounds), format_count(apps), pct(apps, n_ref_apps)
    )
  }),
  format_table_panel("Form of the refusal (applications)", 4),
  format_table_row(
    "Cites a section of the Act", "", format_count(sum(cites_any$cites)),
    pct(sum(cites_any$cites), n_ref_apps)
  ),
  format_table_row(
    "Section not recorded by coder", "", format_count(sum(cites_any$unrecorded)),
    pct(sum(cites_any$unrecorded), n_ref_apps)
  ),
  format_table_row(
    "Gives the appeal period and appellate authority (s.7(8))", "",
    format_count(sum(appeal$given == "yes")), pct(sum(appeal$given == "yes"), n_ref_apps)
  ),
  format_table_row(
    "Gives one of the two", "", format_count(sum(appeal$given == "partial")),
    pct(sum(appeal$given == "partial"), n_ref_apps)
  ),
  format_table_row(
    "Gives neither", "", format_count(sum(appeal$given == "no")), pct(sum(appeal$given == "no"), n_ref_apps)
  )
)

save_table(
  "tab_refusal_reasons",
  "Why offices refused",
  sprintf(
    paste0(
      "%d refusal grounds in %d coded replies that refuse some or all of the request, whenever they ",
      "came. A reply answered by several offices can give several grounds; the last two columns ",
      "count each application once. Excludes %d returns that only ask for clarification. Grounds were ",
      "extracted verbatim and checked blind against the documents; see docs/coding.md. ",
      "%d applications coded as denied have no refusal ground yet."
    ),
    n_ref_grounds, n_ref_apps, dplyr::n_distinct(reasons$app_id[reasons$kind == "clarification"]),
    length(denied_no_ground)
  ),
  "lrrr",
  format_table_row("", "Grounds", "Applications", "\\% of column base"),
  body
)

# Table: the sections offices cited, with the text of the Act ----
## A letter is read against the text in force on its date; every coded letter is dated after
## the DPDP Act's substitution of s.8(1)(j) took effect on 13 November 2025.
section_long <- refusals |>
  dplyr::select(app_id, sections_cited) |>
  tidyr::separate_rows(sections_cited, sep = ",") |>
  dplyr::mutate(sections_cited = stringr::str_trim(sections_cited)) |>
  dplyr::filter(sections_cited != "none", sections_cited != "")

current <- statute |>
  dplyr::filter(!(section == "8(1)(j)" & stringr::str_detect(version, "superseded")))
## A citation without a sub-section (s.6, s.11) is shown with its first listed sub-section
match_section <- function(s) {
  if (s %in% current$section) {
    return(s)
  }
  hit <- current$section[startsWith(current$section, paste0(s, "("))]
  if (length(hit) == 0) NA_character_ else hit[1]
}
section_long$ref <- vapply(section_long$sections_cited, match_section, "")
stopifnot(!anyNA(section_long$ref))

## Grouped by the sub-section shown, so "s.11" and "s.11(1)" count together
section_counts <- section_long |>
  dplyr::group_by(ref) |>
  dplyr::summarise(
    apps = dplyr::n_distinct(app_id),
    bare = any(sections_cited != ref), .groups = "drop"
  ) |>
  dplyr::left_join(dplyr::select(current, section, text), by = c("ref" = "section")) |>
  dplyr::arrange(dplyr::desc(apps), ref)

section_body <- purrr::pmap_chr(section_counts, function(ref, apps, bare, text) {
  label <- if (bare) paste0(ref, "*") else ref
  format_table_row(escape_tex(label), escape_tex(text), format_count(apps))
})

save_table(
  "tab_refusal_sections",
  "Sections of the RTI Act cited in refusals, and what they say",
  paste0(
    "Applications whose refusal cites each section; * some cite the section without a sub-section. ",
    "Text of the RTI Act 2005 as in force when the ",
    "letters were written, from India Code (archived copy; sources in data/reference). ",
    "s.8(1)(j) as substituted by the DPDP Act 2023 from 13 November 2025. ",
    "What offices cited, not whether the refusals were lawful."
  ),
  "lp{11.5cm}r",
  format_table_row("Section", "Text of the Act", "Applications"),
  section_body,
  size = "\\footnotesize"
)

# Appendix list: every refusal ground, in the office's words (English) ----
## The PDF shows the English text; the original-language passages are in the CSV, because the
## build machine may lack fonts for Kannada, Tamil and Devanagari.
state_short <- c(TN = "TN", TG = "TG", KA = "KA", DL = "DL", MH = "MH")
list_rows <- refusals |>
  dplyr::arrange(state, app_id, as.integer(ground_no)) |>
  dplyr::mutate(
    words = stringr::str_squish(text_en),
    sec = dplyr::if_else(sections_cited == "none", "--", sections_cited),
    codes = vapply(
      strsplit(reason_codes, ";"),
      function(x) paste(reason_labels[stringr::str_trim(x)], collapse = "; "), ""
    )
  )
list_lines <- c(
  "\\begin{footnotesize}",
  "\\begin{longtable}{p{1.3cm}p{1.6cm}p{3.6cm}p{8.6cm}}",
  "\\caption{Every refusal ground, in the office's words}\\label{tab:tab_refusal_list}\\\\",
  "\\toprule Application & Section & Reason & What the office wrote (English) \\\\ \\midrule \\endfirsthead",
  "\\toprule Application & Section & Reason & What the office wrote (English) \\\\ \\midrule \\endhead",
  purrr::pmap_chr(
    list(list_rows$app_id, list_rows$sec, list_rows$codes, list_rows$words),
    function(a, s, r, w) format_table_row(a, escape_tex(s), r, escape_tex(w))
  ),
  "\\bottomrule",
  "\\end{longtable}",
  sprintf(
    paste0(
      "\\noindent\\textit{Notes:} %d grounds in %d applications. Translations from Kannada, Tamil, ",
      "Marathi and Hindi by the coders; the original-language text is in data/hand/refusal\\_reasons.csv. ",
      "Passages are given in full. Names and reference numbers are redacted. Not yet checked by a person."
    ),
    n_ref_grounds, n_ref_apps
  ),
  "\\end{footnotesize}"
)
writeLines(list_lines, file.path(paths$tables, "tab_refusal_list.tex"))
