# Table: item-level coding of the worked examples ----
## Issue #8. The item tables cover only the worked examples and four recovered replies so far,
## so this table is not in the paper.
tabs_items <- read_item_tables()
manifest <- readr::read_csv(here::here("data", "raw_manifest.csv"), col_types = "cccc")
problems <- validate_items(tabs_items, rti, manifest)
if (length(problems) > 0) stop("Item tables fail their checks:\n  ", paste(problems, collapse = "\n  "))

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
    "strict needs every element the letter asked for. Coded twice by model and adjudicated; checked counts ",
    "rows a person has read against the document."
  ),
  "llrlcclllll",
  format_table_row(
    "Application", "Letter", "Replies", "Form", "Received", "30 days", "Return", "Items",
    "Strict", "Earlier code", "Checked"
  ),
  body
)
