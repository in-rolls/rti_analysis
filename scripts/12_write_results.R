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
    "Filed: a real registration number on the RA sheet or a portal ",
    "acknowledgment. Notice, no PDF: ",
    "the portal says disposed, returned or rejected, but the reply has not ",
    "been downloaded. No status ",
    "notices reached the inboxes from Telangana, Delhi or Maharashtra, so ",
    "replies left only on those ",
    "portals are not observed."
  ),
  "lrrrrrr",
  format_table_row("State", "Drawn", "Filed", "Portal ack.", "Receipt", "Reply PDF", "Notice, no PDF"),
  c(
    purrr::map_chr(state_order, \(s) audit_row(dplyr::filter(rti, state == s), state_labels[[s]])),
    "\\midrule",
    audit_row(rti, "All")
  )
)

# Table: two coders ----
first_pass <- readr::read_csv(here::here("data", "hand", "responses_coded.csv"),
  col_types = readr::cols(.default = "c"), show_col_types = FALSE, na = ""
)
second <- readr::read_csv(here::here("data", "hand", "second_coding.csv"),
  col_types = readr::cols(.default = "c"), show_col_types = FALSE, na = ""
)
adjudicated <- readr::read_csv(here::here("data", "hand", "coding_adjudicated.csv"),
  col_types = readr::cols(.default = "c"), show_col_types = FALSE, na = ""
)
pairs <- first_pass |> dplyr::inner_join(second, by = "app_id", suffix = c("_a", "_b"))
informed <- c("full", "partial")

agreement_row <- function(label, a, b) {
  a <- dplyr::coalesce(as.character(a), "")
  b <- dplyr::coalesce(as.character(b), "")
  format_table_row(
    label, format_count(length(a)), format_estimate(100 * mean(a == b)),
    sprintf("%.2f", compute_cohen_kappa(a, b))
  )
}

final_disposition <- first_pass |>
  dplyr::select(app_id, disposition) |>
  dplyr::bind_rows(second |> dplyr::filter(!app_id %in% first_pass$app_id) |> dplyr::select(app_id, disposition))
for (i in which(adjudicated$field == "disposition")) {
  final_disposition$disposition[final_disposition$app_id == adjudicated$app_id[i]] <-
    adjudicated$value[i]
}
not_replies <- readr::read_csv(here::here("data", "hand", "manual_corrections.csv"),
  col_types = readr::cols(.default = "c"), show_col_types = FALSE
) |>
  dplyr::filter(action == "not_a_reply") |>
  dplyr::pull(app_id)
final_disposition <- final_disposition |> dplyr::filter(!app_id %in% not_replies)

coding_agreement <- dplyr::tibble(
  measure = c("information", "disposition"),
  agree = c(
    100 * mean((pairs$disposition_a %in% informed) == (pairs$disposition_b %in% informed)),
    100 * mean(pairs$disposition_a == pairs$disposition_b)
  )
)
readr::write_csv(coding_agreement, file.path(paths$tables, "coding_agreement.csv"))

disposition_labels <- c(
  full = "Full information", partial = "Partial information", fee_pending = "Fee asked first",
  denied = "Denied or deflected", returned = "Returned", transferred = "Transferred"
)

save_table(
  "tab_coding",
  "Reply coding: agreement between two independent coders",
  paste0(
    "Panel A: the second coder could not see the first codes. Panel B: disagreements went to an ",
    "adjudicator who could not tell the coders apart. Full now requires ",
    "the Section 25 return to be ",
    "answered as well, which is stricter than the first pass. Reply coding ",
    "cannot be rerun, only audited."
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
    format_table_row("", "", "First pass", "Adjudicated"),
    format_table_panel("Panel B. Disposition counts", 4),
    purrr::imap_chr(disposition_labels, \(label, code) {
      format_table_row(
        label, "", format_count(sum(first_pass$disposition == code)),
        format_count(sum(final_disposition$disposition == code))
      )
    })
  )
)

# Manuscript values and README ----
rate <- \(sample, y = "any") sprintf("%.1f", by_state[[y]][by_state$sample == sample])
effect <- \(sample, y) sprintf("%.1f", effects[[y]][effects$sample == sample])

display_order <- c(
  "Tamil Nadu", "Tamil Nadu, adjusted for office level", "Telangana", "Karnataka", "Delhi",
  "Maharashtra", "All states", "All excl. Telangana"
)
results_table <- c(
  "| State | Past day 30 | Any response (%) | Reply (%) | Information supplied (%) |",
  "| --- | ---: | ---: | ---: | ---: |",
  purrr::map_chr(display_order, \(s) {
    n <- by_state$n[by_state$sample == s]
    sprintf(
      "| %s | %s | %s | %s | %s |", s, ifelse(is.na(n), "", format_count(n)), rate(s), rate(s, "reply"),
      rate(s, "info")
    )
  })
)

agree_rate <- \(model) sprintf("%.0f", coding_agreement$agree[coding_agreement$measure == model])
n_coded <- sum(rti$coded)
n_full <- sum(rti$disposition == "full", na.rm = TRUE)
n_informed <- sum(rti$disposition %in% c("full", "partial"))

## Telangana's status pages, by application
tg_pages <- readr::read_csv(here::here("data", "derived", "status_pages.csv"), show_col_types = FALSE) |>
  dplyr::filter(stringr::str_starts(app_id, "TG")) |>
  dplyr::group_by(app_id) |>
  dplyr::summarise(status = paste(sort(unique(status)), collapse = "+"), .groups = "drop")

fill <- c(
  n_coded = format_count(n_coded), n_full = format_count(n_full), n_informed = format_count(n_informed),
  agree_info = agree_rate("information"), agree_disp = agree_rate("disposition"),
  tg_pages = format_count(nrow(tg_pages)), tg_deemed = format_count(sum(tg_pages$status == "deemed_refusal")),
  tg_unpaid = format_count(sum(tg_pages$status == "fee_unpaid")),
  as_of = format(as_of, "%d %B %Y"), n_drawn = format_count(nrow(rti)), n_filed = format_count(sum(rti$filed)),
  n_past30 = format_count(sum(rti$past30)), results_table = paste(results_table, collapse = "\n"),
  any_extg = rate("All excl. Telangana"), info_extg = rate("All excl. Telangana", "info"),
  any_tn = rate("Tamil Nadu"), any_tn_w = rate("Tamil Nadu, adjusted for office level"),
  any_ka = rate("Karnataka"), any_dl = rate("Delhi"), any_tg = rate("Telangana"),
  b_tn = effect("Tamil Nadu", "b"), se_tn = effect("Tamil Nadu", "se"),
  mde_tn = effect("Tamil Nadu", "mde"),
  b_other = effect("Other states", "b"), se_other = effect("Other states", "se"),
  mde_other = effect("Other states", "mde"),
  b_extg = effect("Excl. Telangana", "b"), se_extg = effect("Excl. Telangana", "se"),
  mde_extg = effect("Excl. Telangana", "mde")
)

readme <- readLines(here::here("docs", "README.md.in"))
for (key in names(fill)) readme <- gsub(paste0("@@", key, "@@"), fill[[key]], readme, fixed = TRUE)
writeLines(readme, here::here("README.md"))

write_macros(fill[names(fill) != "results_table"], here::here("tabs", "macros.tex"))

packages <- c("R", names(jsonlite::read_json(here::here("renv.lock"))$Packages))
versions <- vapply(packages, function(package) {
  if (package == "R") as.character(getRversion()) else as.character(utils::packageVersion(package))
}, character(1))
readr::write_csv(
  data.frame(package = packages, version = versions),
  here::here("other", "r_packages_info.csv")
)
