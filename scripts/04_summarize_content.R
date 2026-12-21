# Table: content of coded replies ----
replies <- rti |> dplyr::filter(coded == 1L)
n_tn <- sum(replies$tn)
n_other <- sum(!replies$tn)
n_all <- nrow(replies)

count_row <- function(label, matches) {
  tamil_nadu <- sum(matches & replies$tn)
  other_states <- sum(matches & !replies$tn)
  total <- tamil_nadu + other_states

  format_table_row(
    paste0("\\quad ", label), format_count(tamil_nadu), format_count(other_states),
    format_count(total), format_count(round(100 * total / n_all))
  )
}

value_rows <- function(column, labels) {
  values <- replies[[column]]
  if (!all(values %in% names(labels))) stop("Unrecognized reply code in ", column)
  purrr::imap_chr(labels, \(label, code) count_row(label, values == code))
}

stopifnot(setequal(reply_clauses$app_id, replies$app_id), !anyNA(reply_clauses$clause_cited))
citations <- reply_clauses |>
  tidyr::separate_longer_delim(clause_cited, delim = stringr::regex("[,;]")) |>
  dplyr::mutate(clause_cited = stringr::str_trim(clause_cited)) |>
  dplyr::filter(clause_cited != "none")

cites <- function(matches) replies$app_id %in% citations$app_id[matches]
clause <- citations$clause_cited
fees <- replies |> dplyr::filter(!is.na(fee_inr))

body <- c(
  format_table_panel("Disposition", 5),
  value_rows("disposition", c(
    full = "Full information", partial = "Partial information", fee_pending = "Fee asked first",
    denied = "Denied or deflected", returned = "Returned", transferred = "Transferred"
  )),
  format_table_panel("Data supplied", 5),
  value_rows("granularity", c(
    format_a = "Application-level register", format_b = "Monthly or category counts",
    format_c = "Period totals", narrative_only = "Prose only", none = "None"
  )),
  format_table_panel("Section 25 annual return", 5),
  value_rows("q3_sec25", c(
    supplied = "Supplied", not_held = "Not held", offered_on_payment = "Offered on payment",
    refused_separate_application = "Told to apply separately",
    referred_to_website = "Referred to website", not_addressed = "Not addressed"
  )),
  format_table_panel("How it arrived", 5),
  value_rows("medium", c(post = "Post", portal = "Portal", email = "Email")),
  format_table_panel("Selected provisions cited (categories can overlap)", 5),
  count_row("Exemption, s.8", cites(stringr::str_detect(clause, "^8(\\(|$)"))),
  count_row("Sections 2(f) or 7(9)", cites(clause %in% c("2(f)", "7(9)"))),
  count_row("Transfer, s.6(3)", cites(clause == "6(3)")),
  count_row("None cited", !replies$app_id %in% citations$app_id)
)

save_table(
  "tab_content",
  "What the coded replies contain",
  sprintf(
    paste0(
      "Each of %d applications counts once per row. Citations include all coded documents. ",
      "Delivery and fees refer to the initial record. %d gave amounts (median Rs %s, maximum Rs %s)."
    ),
    n_all, nrow(fees), format_count(as.integer(round(median(fees$fee_inr)))),
    format_count(as.integer(round(max(fees$fee_inr))))
  ),
  "lrrrr",
  format_table_row(
    "", sprintf("Tamil Nadu (%d)", n_tn), sprintf("Others (%d)", n_other),
    sprintf("All (%d)", n_all), "All (\\%)"
  ),
  body
)

# Table: phone calls, RA2 and RA4 filings only ----
## The denominator is RA2 and RA4 filings, because RA1 and RA3 could not receive calls.
phone_base <- filed |> dplyr::filter(phone_filer == 1L)

calls_per_arm <- function(applications, arm) {
  assigned <- dplyr::filter(applications, legal == arm)
  paste(sum(assigned$phone_call), "/", nrow(assigned))
}

call_row <- function(applications, label) {
  format_table_row(
    label,
    format_count(nrow(applications)),
    format_count(sum(applications$phone_call)),
    format_estimate(100 * mean(applications$phone_call)),
    calls_per_arm(applications, 0L),
    calls_per_arm(applications, 1L)
  )
}

call_reasons <- c(
  clarify = "Clarify what is sought",
  why_filed = "Ask why the filer applied",
  answer_by_phone = "Give an answer by phone",
  confirm_receipt = "Confirm a reply arrived"
)
recorded_calls <- dplyr::filter(phone_base, phone_call == 1L)
stopifnot(all(recorded_calls$call_type %in% names(call_reasons)))

reason_rows <- purrr::imap_chr(call_reasons, \(label, code) {
  count <- sum(recorded_calls$call_type == code)
  format_table_row(paste0("\\quad ", label), "", format_count(count), "", "", "")
})

body <- c(
  format_table_panel("Panel A. By state", 6),
  purrr::map_chr(state_order, \(s) call_row(dplyr::filter(phone_base, state == s), state_labels[[s]])),
  "\\midrule",
  call_row(phone_base, "All"),
  format_table_panel("Panel B. Why the office called", 6),
  reason_rows
)

header <- paste(
  "& & & & \\multicolumn{2}{c}{Calls / filings} \\\\",
  "\\cmidrule(lr){5-6}",
  format_table_row("State", "Filings", "Calls", "Per 100 filings", "Plain", "Legal")
)

save_table(
  "tab_calls",
  "Office phone calls to the filer, RA2 and RA4 filings only",
  sprintf(
    paste0(
      "Only RA2 and RA4 could receive calls. Each filing counts once. ",
      "The notes available on %s include %d calls without dates and may omit other calls. ",
      "Calls do not count toward response rates."
    ),
    format(as_of, "%d %B"), sum(is.na(recorded_calls$call_date))
  ),
  "lrrrrr", header, body
)
