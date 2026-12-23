# What came back: a separate document (ms/received.tex), not part of the paper ----
## Uses the item tables, the office caseload extraction and the CIC returns offices linked to.

items <- readr::read_csv(here::here("data", "hand", "reply_items.csv"), col_types = readr::cols(.default = "c"))
replies <- readr::read_csv(here::here("data", "hand", "replies.csv"), col_types = readr::cols(.default = "c"))
chr <- readr::cols(.default = "c")
caseload <- readr::read_csv(here::here("data", "hand", "office_caseload.csv"), col_types = chr) |>
  dplyr::mutate(dplyr::across(
    c(received, disposed_total, disposed_30, rejected, transferred, pending), as.integer
  ))
cic <- readr::read_csv(here::here("data", "derived", "cic_quarterly_returns.csv"), show_col_types = FALSE) |>
  dplyr::filter(is.na(duplicate_of))
linked <- readr::read_csv(here::here("data", "hand", "linked_documents.csv"), col_types = readr::cols(.default = "c"))

state_of <- \(id) substr(id, 1, 2)
cols <- c(state_order, "All")
col_head <- c(unname(state_labels[state_order]), "All")
count_by_state <- function(ids) {
  n <- table(factor(state_of(ids), levels = state_order))
  c(as.integer(n), length(ids))
}
row_tex <- function(label, values) format_table_row(label, format_count(values))
panel_tex <- function(title, width = length(cols) + 1) {
  sprintf("\\multicolumn{%d}{l}{\\textit{%s}} \\\\", width, title)
}

# Table 1: what came back, by state ----
reg <- dplyr::filter(items, element == "register")
ret <- dplyr::filter(items, element == "sec25")
form_rows <- list(
  "Application-level entries (A)" = reg$reply_id[reg$form == "A"],
  "Monthly or category counts (B)" = reg$reply_id[reg$form == "B"],
  "Period totals (C)" = reg$reply_id[reg$form == "C"],
  "Description only" = reg$reply_id[reg$form == "narrative"],
  "No register content" = reg$reply_id[reg$form == "none"]
)
return_rows <- list(
  "Full year supplied" = ret$reply_id[ret$status == "supplied" & !is.na(ret$return_year)],
  "Supplied without a documented full year" = ret$reply_id[ret$status == "supplied" & is.na(ret$return_year)],
  "Nil report stated" = ret$reply_id[ret$status == "reported_zero"],
  "Stated not held" = ret$reply_id[ret$status == "not_held"],
  "Offered on payment or inspection" = ret$reply_id[ret$status %in% c("payment_offered", "inspection_offered")],
  "Referred elsewhere (website, CIC)" = ret$reply_id[ret$status == "referred_elsewhere"],
  "Refused" = ret$reply_id[ret$status == "refused"],
  "Silent" = ret$reply_id[ret$status == "silent"],
  "Transferred" = ret$reply_id[ret$status == "transferred_away"],
  "Missing enclosure" = ret$reply_id[ret$status == "enclosure_missing"]
)
stopifnot(identical(sort(unlist(return_rows, use.names = FALSE)), sort(replies$reply_id)))
body1 <- c(
  row_tex("Applications with a coded reply", count_by_state(unique(replies$app_id))),
  row_tex("Office replies coded", count_by_state(replies$app_id)),
  "\\addlinespace", panel_tex("Panel A. The register (replies)"),
  purrr::imap_chr(form_rows, \(ids, label) row_tex(paste0("\\quad ", label), count_by_state(sub("-R\\d+$", "", ids)))),
  "\\addlinespace", panel_tex("Panel B. The Section 25 annual return (replies)"),
  purrr::imap_chr(return_rows, \(ids, label) {
    row_tex(paste0("\\quad ", label), count_by_state(sub("-R\\d+$", "", ids)))
  }),
  "\\addlinespace",
  row_tex("Data linked instead of attached (replies)", count_by_state(unique(linked$app_id)))
)
save_table(
  "tab_rcv_overview", "What came back, by state",
  paste(
    "Every office reply coded item by item; an application can have several replies (transferees, branches).",
    "Register form as in our letter: A entries, B counts by month or category, C totals for the period.",
    "Linked: DL-027, DL-039 and DL-040 gave a web link to the data; see the linked records below."
  ),
  paste0("l", strrep("r", length(cols))),
  format_table_row("", col_head), body1
)

# Table 2: item by item ----
element_label <- c(
  register = "Register (any form)", received = "Applications received", disposed_30 = "Disposed within 30 days",
  rejected_clause = "Rejected, by clause", transferred = "Transferred under s.6(3)", pending = "Pending",
  by_month = "By month", by_category = "By requester category", by_subject = "By subject",
  field_a = "(a) Date of receipt", field_b = "(b) Mode of receipt", field_c = "(c) Requester category",
  field_d = "(d) Subject", field_e = "(e) BPL fee exemption", field_f = "(f) Date of disposal",
  field_g = "(g) Disposition", field_h = "(h) Exemption clause", field_i = "(i) Transferred to",
  sec25 = "Section 25 annual return"
)
status_group <- c(
  supplied = "Supplied", reported_zero = "Supplied", fallback_used = "Fallback",
  not_held = "Not held", not_in_entries = "Absent",
  refused = "Refused",
  inspection_offered = "Inspect or pay", payment_offered = "Inspect or pay",
  referred_elsewhere = "Elsewhere", transferred_away = "Elsewhere",
  silent = "Silent", enclosure_missing = "Missing"
)
status_cols <- unique(unname(status_group))
stopifnot(all(items$status %in% c(names(status_group), "not_asked")))
item_shares <- items |>
  dplyr::filter(status != "not_asked") |>
  dplyr::mutate(group = factor(status_group[status], levels = status_cols)) |>
  dplyr::count(element, group, .drop = FALSE) |>
  dplyr::group_by(element) |>
  dplyr::mutate(n_asked = sum(n), share = 100 * n / n_asked) |>
  dplyr::ungroup()
body2 <- purrr::map_chr(names(element_label), function(e) {
  d <- dplyr::filter(item_shares, element == e)
  shares <- sprintf("%.0f", d$share[match(status_cols, d$group)])
  format_table_row(element_label[[e]], format_count(d$n_asked[1]), shares)
})
body2 <- append(body2, "\\addlinespace", after = 9)
body2 <- append(body2, "\\addlinespace", after = 1)
save_table(
  "tab_rcv_items", "What each office reply did with each item we asked for (\\% of replies)",
  paste(
    "One row per office reply and item; N excludes items the letter version did not ask for.",
    "Supplied includes zero. Fallback means an accepted alternative. Absent means missing from the entries.",
    "Not held: the office says it keeps no such record. Elsewhere: referred to a website, the CIC or another office.",
    "Missing: an enclosure the letter names is not in the file."
  ),
  paste0("lr", strrep("r", length(status_cols))),
  format_table_row("Item", "N", status_cols), body2
)

# Table 3: examples of each kind of answer ----
example_ids <- c(
  "Application-level register (A)" = "KA-019-R1", "Counts by quarter (B)" = "DL-014-R1",
  "Period totals (C)" = "TN-052-R1", "Description only" = "DL-021-R1",
  "Inspection offered" = "DL-024-R1", "Refused (s.11)" = "DL-005-R1", "Not held" = "TN-027-R1",
  "Link to the data" = "DL-039-R1", "Return supplied" = "KA-019-R1"
)
example_element <- c(rep("register", 8), "sec25")
examples <- purrr::map2_dfr(example_ids, example_element, function(id, e) {
  row <- dplyr::filter(items, reply_id == id, element == e)
  if (nrow(row) == 0) stop("Example missing: ", id, " ", e)
  text <- dplyr::coalesce(dplyr::na_if(row$office_text_en, ""), row$note)
  tibble::tibble(reply_id = id, page = row$page, text = stringr::str_trunc(text, 150))
}) |>
  dplyr::mutate(kind = names(example_ids))
body3 <- sprintf(
  "%s & %s & %s & \\parbox[t]{9cm}{\\raggedright %s} \\\\",
  examples$kind, examples$reply_id, examples$page, escape_tex(examples$text)
)
save_table(
  "tab_rcv_examples", "One reply of each kind, in the office's words",
  paste(
    "English translation where the original is not in English; names and numbers redacted.",
    "Page: page of the reply file the text comes from. Text cut at 150 characters.",
    "Full text, file and page for every reply are in data/hand/reply\\_items.csv."
  ),
  "lllp{9cm}", format_table_row("Kind of answer", "Reply", "Page", "What the office wrote"), body3,
  size = "\\footnotesize"
)

# Table 4: coverage ----
window <- as.Date(c("2025-08-01", "2026-07-31"))
coverage <- caseload |>
  dplyr::mutate(
    start = as.Date(period_start), end = as.Date(period_end),
    period = dplyr::case_when(
      is.na(start) | is.na(end) ~ "No dates given",
      in_period_only == "no" ~ "Another period (calendar or financial year)",
      start <= window[1] + 31 & end >= window[2] - 31 ~ "All 12 months",
      TRUE ~ "Part of the 12 months"
    ),
    offices = dplyr::if_else(
      grepl("^this office", offices_covered, ignore.case = TRUE), "This office only", "Wider or other unit"
    )
  )
cov_rows <- function(var, levels) {
  purrr::map_chr(levels, function(l) {
    v <- purrr::map_int(c("A", "B", "C"), \(f) sum(coverage[[var]] == l & coverage$form == f))
    format_table_row(paste0("\\quad ", l), format_count(c(v, sum(v))))
  })
}
body4 <- c(
  panel_tex("Panel A. Period the figures cover", 5),
  cov_rows("period", c(
    "All 12 months", "Part of the 12 months", "Another period (calendar or financial year)", "No dates given"
  )),
  "\\addlinespace", panel_tex("Panel B. Offices the figures cover", 5),
  cov_rows("offices", c("This office only", "Wider or other unit"))
)
save_table(
  "tab_rcv_coverage", "Coverage of the register content, by form (office replies)",
  paste(
    "Replies with register content. We asked for 1 August 2025 to 31 July 2026;",
    "all 12 months allows a month's slack at each end.",
    "Another period: figures that cannot be cut to our window, such as calendar-year returns.",
    "Wider: a district, department or several units reported together."
  ),
  "lrrrr", format_table_row("", "Entries (A)", "Counts (B)", "Totals (C)", "All"), body4
)

# Table 5: the offices' RTI caseload ----
in_window <- dplyr::filter(caseload, in_period_only == "yes", !is.na(received), received > 0)
summ <- function(d) {
  pct30 <- 100 * pmin(d$disposed_30, d$received) / d$received
  q <- \(x, f) if (sum(!is.na(x)) == 0) "" else f(x)
  c(
    nrow(d) |> format_count(),
    q(d$received, \(x) format_count(round(stats::median(x)))),
    q(d$received, \(x) {
      sprintf("%s--%s", format_count(round(stats::quantile(x, 0.25))), format_count(round(stats::quantile(x, 0.75))))
    }),
    q(d$received, \(x) sprintf("%s--%s", format_count(min(x)), format_count(max(x)))),
    format_count(sum(!is.na(pct30))),
    q(pct30, \(x) sprintf("%.0f", stats::median(x, na.rm = TRUE))),
    format_count(sum(pct30 >= 100, na.rm = TRUE)),
    q(d$rejected, \(x) sprintf("%.0f", stats::median(100 * x / d$received, na.rm = TRUE))),
    q(d$transferred, \(x) sprintf("%.0f", stats::median(100 * x / d$received, na.rm = TRUE)))
  )
}
by_state <- purrr::map(c(state_order, "All"), function(s) {
  if (s == "All") in_window else dplyr::filter(in_window, substr(reply_id, 1, 2) == s)
})
stats <- do.call(cbind, purrr::map(by_state, summ))
labels5 <- c(
  "Offices with a received figure", "Received: median", "\\quad interquartile range", "\\quad smallest to largest",
  "Offices with a 30-day figure", "Disposed within 30 days: median \\%", "\\quad offices at 100\\%",
  "Rejected: median \\% of received", "Transferred: median \\% of received"
)
sent <- c(
  "Offices that sent figures" = nrow(caseload),
  "\\quad for our 12-month window" = sum(caseload$in_period_only == "yes"),
  "\\quad received stated or summed" = sum(caseload$received_how %in% c("stated", "summed", "zero_stated")),
  "\\quad received counted from entries" = sum(caseload$received_how == "counted")
)
sent_rows <- purrr::imap_chr(sent, function(n, label) {
  ids <- switch(label,
    "Offices that sent figures" = caseload$reply_id,
    "\\quad for our 12-month window" = caseload$reply_id[caseload$in_period_only == "yes"],
    "\\quad received stated or summed" =
      caseload$reply_id[caseload$received_how %in% c("stated", "summed", "zero_stated")],
    caseload$reply_id[caseload$received_how == "counted"]
  )
  row_tex(label, count_by_state(ids))
})
body5 <- c(
  panel_tex("Panel A. What the offices sent"), sent_rows, "\\addlinespace",
  panel_tex("Panel B. What they reported, August 2025 to July 2026"),
  purrr::map_chr(seq_along(labels5), \(i) format_table_row(labels5[i], stats[i, ]))
)
save_table(
  "tab_rcv_caseload", "The offices' own RTI caseload, as reported in their replies",
  paste(
    "Office replies with register figures; one row per office.",
    "Panel B: figures for our window with received above zero.",
    "Disposed within 30 days may include applications carried in from before August 2025; capped at 100\\%.",
    "Model-coded (blind second pass on 91 of 144, disagreements settled at the page); not yet checked by a person."
  ),
  paste0("l", strrep("r", length(cols))),
  format_table_row("", col_head), body5
)

# Figure 1: one dot per office ----
dots <- in_window |>
  dplyr::filter(!is.na(disposed_30)) |>
  dplyr::mutate(
    state = factor(state_labels[substr(reply_id, 1, 2)], levels = state_labels[state_order]),
    pct30 = 100 * pmin(disposed_30, received) / received,
    source = dplyr::if_else(received_how == "counted", "Counted from entries", "Stated or summed")
  )
fig_dots <- ggplot2::ggplot(dots, ggplot2::aes(received, pct30, color = state, shape = source)) +
  ggplot2::geom_point(size = 2, alpha = 0.85) +
  ggplot2::scale_x_log10() +
  ggplot2::scale_shape_manual(values = c("Counted from entries" = 16, "Stated or summed" = 1)) +
  ggplot2::labs(x = "Applications received, Aug 2025 to Jul 2026 (log scale)", y = "Disposed within 30 days (%)") +
  ggplot2::guides(color = ggplot2::guide_legend(nrow = 1), shape = ggplot2::guide_legend(nrow = 1)) +
  theme_rti() +
  ggplot2::theme(legend.box = "vertical", legend.spacing.y = ggplot2::unit(0, "pt"))
save_figure(fig_dots, "fig_rcv_offices", height = 3.6)
save_figure_note(
  "fig_rcv_offices", "Caseload and speed, one dot per office",
  paste(
    "Offices whose reply gives both applications received and disposals within 30 days for our window.",
    "Disposals may include applications carried in from before August 2025; capped at 100\\%.",
    "Filled: counted from the register's entries; open: printed or summed by the office."
  )
)

# Table 6: RTI history from the CIC returns offices linked to ----
history <- cic |>
  dplyr::mutate(
    period = sprintf("%s Q%d", fy, quarter),
    office = dplyr::recode(app_id,
      `DL-027` = "Directorate of Economics and Statistics", `DL-039` = "Shaheed Rajguru College"
    )
  ) |>
  dplyr::arrange(app_id, fy, quarter)
body6 <- purrr::map_chr(seq_len(nrow(history)), function(i) {
  h <- history[i, ]
  format_table_row(
    if (i == 1 || history$app_id[i - 1] != h$app_id) sprintf("%s (%s)", h$app_id, h$office) else "",
    h$period, format_count(c(h$opening, h$received_transfer, h$received, h$transferred, h$rejected, h$replied))
  )
})
save_table(
  "tab_rcv_history", "Two offices' RTI history, from the quarterly returns they linked to",
  paste(
    "Block I of the CIC quarterly return form, as printed; the financial year runs April to March.",
    "Received: in the quarter, including cases later transferred out.",
    "Balances do not always carry over between quarters.",
    "DL-039's site posts its 2023-24 Q1 form twice; the copy is dropped."
  ),
  "llrrrrrr",
  format_table_row("Office", "Quarter", "Opening", "In by transfer", "Received", "Transferred", "Rejected", "Replied"),
  body6,
  size = "\\footnotesize"
)

# Appendix: the register office by office (longtable) ----
how_code <- c(stated = "s", summed = "+", counted = "c", zero_stated = "0", not_given = "")
fmt_m <- function(v, h) ifelse(is.na(v), "--", paste0(format_count(v), "\\textsuperscript{", how_code[h], "}"))
appendix <- caseload |>
  dplyr::arrange(match(substr(reply_id, 1, 2), state_order), reply_id) |>
  dplyr::mutate(
    period = dplyr::if_else(
      is.na(period_start), "--",
      paste(format(as.Date(period_start), "%b %y"), "to", format(as.Date(period_end), "%b %y"))
    ),
    row = sprintf(
      "%s & %s & %s%s & %s & %s & %s & %s & %s & %s & %s \\\\",
      reply_id, form, period, dplyr::if_else(in_period_only == "no", "*", ""),
      fmt_m(received, received_how), fmt_m(disposed_total, disposed_total_how), fmt_m(disposed_30, disposed_30_how),
      fmt_m(rejected, rejected_how), fmt_m(transferred, transferred_how), fmt_m(pending, pending_how),
      escape_tex(stringr::str_trunc(gsub("[0-9a-f]{8,} ?", "", dplyr::coalesce(pages, "")), 12))
    )
  )
register_header <- c(
  "\\toprule",
  format_table_row(
    "Reply", "Form", "Period", "Received", "Disposed", "In 30 days", "Rejected", "Transferred", "Pending", "Pages"
  ),
  "\\midrule"
)
writeLines(c(
  "{\\footnotesize\\setlength{\\tabcolsep}{2pt}", "\\begin{longtable}{llllllllll}",
  "\\caption{The register, office by office}\\label{tab:tab_rcv_appendix} \\\\",
  register_header, "\\endfirsthead", register_header, "\\endhead",
  appendix$row, "\\bottomrule", "\\end{longtable}",
  paste(
    "\\textit{Notes:} One row per office reply with register content. Superscripts: s stated by the office,",
    "+ summed from months or categories, c counted from entries, 0 a printed nil. *Figures for another period.",
    "Pages: pages of the cited file (data/hand/office\\_caseload.csv). Model-coded, not yet checked by a person.}"
  )
), file.path(paths$tables, "tab_rcv_appendix.tex"))

# Table 7: what the links held and what we took from them ----
cic_all <- readr::read_csv(here::here("data", "derived", "cic_quarterly_returns.csv"), show_col_types = FALSE)
register_counts <- readr::read_csv(here::here("data", "hand", "linked_register_counts.csv"), col_types = chr) |>
  dplyr::arrange(fy, quarter)
link_rows <- tibble::tribble(
  ~app_id, ~office, ~asked, ~link,
  "DL-027", "Directorate of Economics and Statistics", "Section 25 return", "Directorate's site: one PDF",
  "DL-039", "Shaheed Rajguru College", "All three items", "College's RTI-Report page: quarterly returns",
  "DL-040", "Shaheed Sukhdev College of Business Studies", "Register and return", "College's site: one register PDF"
)
body7 <- purrr::pmap_chr(link_rows, function(app_id, office, asked, link) {
  got <- linked[linked$app_id == app_id & linked$status == "fetched", ]
  forms <- cic_all[cic_all$app_id == app_id & is.na(cic_all$duplicate_of), ]
  forms <- dplyr::arrange(forms, fy, quarter)
  reg <- register_counts[register_counts$app_id == app_id, ]
  took <- if (nrow(reg) > 0) {
    sprintf(
      "Entries by quarter, %s Q%s to Q%s: %s (model count for a different period)",
      reg$fy[1], reg$quarter[1], reg$quarter[nrow(reg)], paste(reg$entries, collapse = ", ")
    )
  } else if (nrow(forms) == 0) {
    "Nothing yet"
  } else {
    sprintf(
      "Block I of %d quarterly forms, %s Q%d to %s Q%d (Table~\\ref{tab:tab_rcv_history})", nrow(forms),
      forms$fy[1], forms$quarter[1], forms$fy[nrow(forms)], forms$quarter[nrow(forms)]
    )
  }
  format_table_row(
    sprintf("%s (%s)", app_id, office), asked, link,
    if (nrow(got) == 0) {
      "Not downloaded: site does not answer from outside India"
    } else if (nrow(forms) > 0) {
      sprintf("%d file%s, %d unique forms", nrow(got), if (nrow(got) > 1) "s" else "", nrow(forms))
    } else {
      sprintf("%d file%s: a register (downloaded by an RA in India)", nrow(got), if (nrow(got) > 1) "s" else "")
    },
    took
  )
})
save_table(
  "tab_rcv_links", "Replies that gave a web link in place of the record",
  paste(
    "Asked: the items of our letter the reply answered with a link. Files are fetched by make fetch-linked",
    "from the addresses in data/hand/linked\\_documents.csv and pinned by checksum.",
    "Linked content is shown apart from what the replies themselves supplied (Tables 1 and 2)."
  ),
  "p{3.2cm}p{2cm}p{3cm}p{3cm}p{3.6cm}",
  format_table_row("Reply", "Asked", "Link to", "What we got", "What we took from it"), body7,
  size = "\\footnotesize"
)

# Screenshots of original pages, redacted (figs/shot_*.pdf, built by make screenshots) ----
shown <- c("A_KA019", "B_DL014", "C_TN052", "R_DL005", "S_KA019", "Q_DL039")
shots <- readr::read_csv(here::here("data", "hand", "screenshots.csv"), col_types = readr::cols(.default = "c")) |>
  dplyr::filter(shot %in% shown) |>
  dplyr::arrange(match(shot, shown))
shot_tex <- purrr::pmap_chr(shots, function(shot, kind, reply_id, source, page, caption, ...) {
  where <- if (source == "linked") "linked document" else sprintf("reply %s, page %s", reply_id, page)
  paste(
    "\\begin{figure}[!htbp]\\centering\\small",
    sprintf("\\caption*{\\textbf{%s.} %s (%s)}", escape_tex(kind), escape_tex(caption), where),
    sprintf("\\includegraphics[width=0.85\\textwidth,height=0.33\\textheight,keepaspectratio]{shot_%s.pdf}", shot),
    "\\end{figure}",
    sep = "\n"
  )
})
writeLines(c(
  "\\section*{Appendix: what the replies look like}",
  paste(
    "\\noindent{\\footnotesize Six pages, to show the range of what came back.",
    "Black boxes cover names, addresses, registration and file",
    "numbers and officials' names and signatures; they are set in the image pixels, so nothing lies under them.",
    "Crops and boxes are in data/hand/screenshots.csv; make screenshots rebuilds the images from the",
    "pinned originals.}"
  ),
  shot_tex
), file.path(paths$tables, "rcv_shots.tex"))
