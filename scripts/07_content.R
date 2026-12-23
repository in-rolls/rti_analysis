# Table: content of coded replies ----
replies <- rti |> dplyr::filter(coded == 1L)
n_tn <- sum(replies$tn)
n_other <- sum(!replies$tn)
n_all <- nrow(replies)

count_row <- function(label, cond) {
  a <- sum(cond & replies$tn)
  b <- sum(cond & !replies$tn)
  format_table_row(
    paste0("\\quad ", label), format_count(a), format_count(b), format_count(a + b),
    format_count(as.integer(round(100 * (a + b) / n_all)))
  )
}

value_rows <- function(var, map) {
  purrr::imap_chr(map, \(lab, val) count_row(lab, replies[[var]] == val))
}

clause <- replies$clause_cited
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
  format_table_panel("Provisions cited", 5),
  count_row("Exemption, s.8", stringr::str_detect(clause, "^8")),
  count_row("Sections 2(f) or 7(9)", stringr::str_detect(clause, "2\\(f\\)|7\\(9\\)")),
  count_row("Transfer, s.6(3)", clause == "6(3)"),
  count_row("None", clause == "none")
)

save_table(
  "tab_content",
  "What the coded replies contain",
  sprintf(
    paste0(
      "All %d coded replies, whenever they came. Double-coded blind, with ",
      "disagreements adjudicated. Fees were quoted in %d replies (median Rs %s, maximum Rs ",
      "%s)."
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
stopifnot(nrow(phone_base) == 500)

call_row <- function(applications, label) {
  p0 <- applications |> dplyr::filter(legal == 0)
  p1 <- applications |> dplyr::filter(legal == 1)
  format_table_row(
    label, format_count(nrow(applications)), format_count(sum(applications$phone_call)),
    format_estimate(100 * mean(applications$phone_call)),
    paste0(sum(p0$phone_call), " / ", nrow(p0)), paste0(sum(p1$phone_call), " / ", nrow(p1))
  )
}

type_row <- function(label, val) {
  format_table_row(
    paste0("\\quad ", label), "", format_count(sum(phone_base$call_type == val, na.rm = TRUE)), "",
    "", ""
  )
}

body <- c(
  format_table_panel("Panel A. By state", 6),
  purrr::map_chr(state_order, \(s) call_row(dplyr::filter(phone_base, state == s), state_labels[[s]])),
  "\\midrule",
  call_row(phone_base, "All"),
  format_table_panel("Panel B. Why the office called", 6),
  type_row("Clarify what is sought", "clarify"),
  type_row("Ask why the filer applied", "why_filed"),
  type_row("Give an answer by phone", "answer_by_phone"),
  type_row("Confirm a reply arrived", "confirm_receipt")
)

header <- paste(
  "& & & & \\multicolumn{2}{c}{Calls / filings} \\\\",
  "\\cmidrule(lr){5-6}",
  format_table_row("State", "Filings", "Calls", "Per 100 filings", "Plain", "Legal")
)

save_table(
  "tab_calls",
  "Office phone calls to the filer, RA2 and RA4 filings only",
  sprintf(paste0(
    "Only RA2 and RA4 could receive calls, so other filings are excluded and ",
    "calls never enter response rates. Taken from RA notes up to %s, so ",
    "possibly undercounted. The Act requires no reason from the applicant ",
    "(s.6(2))."
  ), format(as_of, "%d %B")),
  "lrrrrr", header, body
)

# Item-level coding of office replies ----
examples <- joined |>
  dplyr::filter(!is.na(n_replies)) |>
  dplyr::arrange(match(state, state_order), app_id)

## Every application whose disposition changes under the item rule, with the old and new codes
readr::write_csv(
  dplyr::select(
    examples, app_id, template_version, n_replies, register_form, received, disposed_30,
    return_status, return_year, disposition_items, disposition_strict, disposition, n_checked, n_rows
  ),
  file.path(paths$tables, "items_examples.csv")
)

yes_no <- \(x) dplyr::if_else(x, "Yes", "No", missing = "No")
version_label <- c(
  "wave1-rti-information-v1" = "TN", v3 = "v3", v4_mh150 = "MH v4", v6_mh150 = "MH v6"
)
old_label <- c(
  full = "Full", partial = "Partial", denied = "Denied", returned = "Returned",
  transferred = "Transferred", fee_pending = "Fee first"
)
new_label <- c(full = "Full", partial = "Partial", none_sent = "None sent")
return_label <- \(status, year) {
  dplyr::case_when(
    status == "supplied" & !is.na(year) ~ paste0("Supplied (", year, ")"),
    status == "supplied" ~ "Supplied",
    status == "not_held" ~ "Not held",
    TRUE ~ stringr::str_to_sentence(gsub("_", " ", status))
  )
}

body <- purrr::pmap_chr(examples, \(...) {
  r <- list(...)
  format_table_row(
    r$app_id, version_label[[r$template_version]], format_count(r$n_replies),
    dplyr::coalesce(r$register_form, ""), yes_no(r$received), yes_no(r$disposed_30),
    return_label(r$return_status, r$return_year), new_label[[r$disposition_items]],
    new_label[[r$disposition_strict]], dplyr::coalesce(old_label[r$disposition], "Not coded"),
    sprintf("%d of %d", r$n_checked, r$n_rows)
  )
})

save_table(
  "tab_items_examples",
  "What each coded application supplied, item by item",
  paste0(
    "One row per application, combining all its office replies. Form is the most detailed register ",
    "form any reply gave (A entries, B counts, C totals). Received and 30 days: the number can be read or ",
    "counted. Full needs both and the Section 25 return supplied or stated not held; ",
    "strict needs every element the letter asked for. Model-coded; checked counts ",
    "rows a person has read against the document."
  ),
  "llrlcclllll",
  format_table_row(
    "Application", "Letter", "Replies", "Form", "Received", "30 days", "Return", "Items",
    "Strict", "Earlier code", "Checked"
  ),
  body
)

# Crosswalk: the earlier code against the item rule (Gaurav, 22 Dec) ----
## One row per coded application, with what moved it; and a count table, earlier code by item rule.
why_not_full <- function(r) {
  reasons <- c(
    if (!isTRUE(r$received)) "received not readable",
    if (!isTRUE(r$disposed_30)) "30-day figure not readable",
    if (isTRUE(r$coverage_part)) "register covers part of the period or office",
    if (!isTRUE(r$return_ok)) paste0("return ", gsub("_", " ", r$return_status))
  )
  if (length(reasons) == 0) "" else paste(reasons, collapse = "; ")
}
crosswalk <- joined |>
  dplyr::filter(!is.na(n_replies)) |>
  dplyr::mutate(earlier = dplyr::coalesce(disposition, "not coded")) |>
  dplyr::arrange(match(state, state_order), app_id)
crosswalk$why <- purrr::map_chr(seq_len(nrow(crosswalk)), function(k) {
  r <- as.list(crosswalk[k, ])
  switch(r$disposition_items,
    full = "item rule met",
    none_sent = "nothing sent",
    why_not_full(r)
  )
})
readr::write_csv(
  dplyr::select(
    crosswalk, app_id, earlier,
    item_rule = disposition_items, strict = disposition_strict,
    why, register_form, received, disposed_30, coverage_part, return_status
  ) |>
    dplyr::mutate(changed = earlier != item_rule, .after = strict),
  file.path(paths$tables, "items_crosswalk.csv")
)
earlier_levels <- c("full", "partial", "denied", "returned", "fee_pending", "not coded")
new_levels <- c("full", "partial", "none_sent")
cw <- table(factor(crosswalk$earlier, earlier_levels), factor(crosswalk$disposition_items, new_levels))
cw_label <- c(old_label, "not coded" = "Not coded")
save_table(
  "tab_items_crosswalk", "Earlier codes against the item rule, applications with item rows",
  paste(
    "Rows: the earlier code, from the first reply. Columns: the item rule (full needs received and the 30-day",
    "figure, coverage other than known partial, and a full-year return or a statement it is not held). Changes,",
    "with reasons, appear in tabs/items\\_crosswalk.csv. Model-coded, not yet checked by a person."
  ),
  "lrrrr",
  "Earlier code & Full & Partial & None sent & All \\\\",
  c(
    purrr::map_chr(earlier_levels, \(l) format_table_row(cw_label[[l]], format_count(c(cw[l, ], sum(cw[l, ]))))),
    "\\addlinespace",
    format_table_row("All", format_count(c(colSums(cw), sum(cw))))
  )
)
