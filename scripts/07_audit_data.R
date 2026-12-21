# Table: what the originals hold ----
audit_row <- function(applications, label) {
  filed_apps <- applications |> dplyr::filter(filed == 1L)
  has_notice <- !is.na(filed_apps$disposed_on) | !is.na(filed_apps$returned_on) |
    !is.na(filed_apps$rejected_on)
  format_table_row(
    label, format_count(nrow(applications)), format_count(nrow(filed_apps)),
    format_count(sum(!is.na(filed_apps$ack_date))),
    format_count(sum(filed_apps$n_receipts > 0)),
    format_count(sum(filed_apps$n_reply_pdfs > 0)),
    format_count(sum(has_notice & filed_apps$n_reply_pdfs == 0))
  )
}

save_table(
  "tab_audit",
  "What the original inputs cover",
  paste0(
    "Filing evidence includes registration numbers, acknowledgments and portal decisions. ",
    "Unpaid attempts are excluded. Notice without a PDF means an email or status page ",
    "records disposal, return or rejection but we have no reply PDF. A notice alone ",
    "does not establish whether the office supplied information."
  ),
  "lrrrrrr",
  format_table_row("State", "Drawn", "Filed", "Portal ack.", "Receipt", "Reply PDF", "Notice, no PDF"),
  c(
    purrr::map_chr(state_order, \(s) audit_row(dplyr::filter(rti, state == s), state_labels[[s]])),
    "\\midrule",
    audit_row(rti, "All")
  )
)

# Agreement across coding passes ----
first_pass <- readr::read_csv(here::here("data", "hand", "responses_coded.csv"),
  col_types = readr::cols(.default = "c"), show_col_types = FALSE, na = ""
)
second <- readr::read_csv(here::here("data", "hand", "second_coding.csv"),
  col_types = readr::cols(.default = "c"), show_col_types = FALSE, na = ""
)
pairs <- dplyr::inner_join(first_pass, second, by = "app_id", suffix = c("_a", "_b"), relationship = "one-to-one")
informed <- c("full", "partial")

agreement_row <- function(label, a, b) {
  a <- dplyr::coalesce(as.character(a), "")
  b <- dplyr::coalesce(as.character(b), "")
  format_table_row(
    label, format_count(length(a)), format_estimate(100 * mean(a == b)),
    sprintf("%.2f", compute_cohen_kappa(a, b))
  )
}

# Use the same application outcomes as the content table, including replies after a transfer.
final_replies <- dplyr::filter(rti, coded == 1L)

readr::write_csv(
  dplyr::tibble(
    n_pairs = nrow(pairs),
    measure = c("information", "disposition"),
    agree = c(
      100 * mean((pairs$disposition_a %in% informed) == (pairs$disposition_b %in% informed)),
      100 * mean(pairs$disposition_a == pairs$disposition_b)
    )
  ),
  file.path(paths$tables, "coding_agreement.csv")
)

disposition_labels <- c(
  full = "Full information", partial = "Partial information", fee_pending = "Fee asked first",
  denied = "Denied or deflected", returned = "Returned", transferred = "Transferred"
)

save_table(
  "tab_coding",
  "Agreement between two coding passes and final application outcomes",
  paste0(
    "Panel A compares records in both Claude passes before corrections. ",
    "The second pass was blind to the first. The passes share a model. ",
    "Panel B compares the original first pass with final application counts after review, ",
    "exclusions and replies from other offices. The two columns can cover different applications."
  ),
  "lrrr",
  format_table_row("", "N", "Agree (\\%)", "Kappa"),
  c(
    format_table_panel("Panel A. Agreement", 4),
    agreement_row(
      "Information supplied, yes or no", pairs$disposition_a %in% informed,
      pairs$disposition_b %in% informed
    ),
    agreement_row("Disposition", pairs$disposition_a, pairs$disposition_b),
    agreement_row("Data format", pairs$granularity_a, pairs$granularity_b),
    agreement_row("Section 25 return", pairs$q3_sec25_a, pairs$q3_sec25_b),
    agreement_row("Reply date", pairs$response_date_a, pairs$response_date_b),
    "\\midrule",
    format_table_row("", "", "First pass", "Final"),
    format_table_panel("Panel B. Disposition counts", 4),
    purrr::imap_chr(disposition_labels, \(label, code) {
      format_table_row(
        label, "", format_count(sum(first_pass$disposition == code)),
        format_count(sum(final_replies$disposition == code))
      )
    })
  )
)
