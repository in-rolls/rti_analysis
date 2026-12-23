# Table: item-level coding of office replies ----
tabs_items <- read_item_tables()
manifest <- readr::read_csv(here::here("data", "raw_manifest.csv"), col_types = "cccc")
problems <- validate_items(tabs_items, rti, manifest)
if (length(problems) > 0) stop("Item tables fail their checks:\n  ", paste(problems, collapse = "\n  "))

## Join the summary to the application file, refusing a join that changes the row count
join_items <- function(applications, summary) {
  if (anyDuplicated(summary$app_id)) stop("Item summary has an application twice")
  out <- dplyr::left_join(applications, summary, by = "app_id")
  if (nrow(out) != nrow(applications)) stop("Joining the item summary changed the application count")
  out
}

summary_items <- summarize_items(tabs_items)
joined <- join_items(rti, summary_items)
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
