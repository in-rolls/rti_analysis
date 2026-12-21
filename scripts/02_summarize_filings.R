frame_sizes <- readr::read_csv(here::here("data", "derived", "frame_sizes.csv"), show_col_types = FALSE)

# Table: sample and filing by state ----
sample_row <- function(applications, label, frame = NA) {
  filing_dates <- applications |>
    dplyr::filter(filed == 1L, !is.na(filing_date)) |>
    dplyr::pull(filing_date)
  filing_window <- if (length(filing_dates)) {
    paste(format(range(filing_dates), "%d %b"), collapse = " to ")
  } else {
    ""
  }

  format_table_row(
    label, format_count(frame), format_count(nrow(applications)),
    paste0(format_count(sum(applications$legal == 0)), " / ", format_count(sum(applications$legal == 1))),
    format_count(sum(applications$filed)),
    format_estimate(100 * mean(applications$filed)),
    format_count(sum(applications$past30)),
    filing_window
  )
}

body <- c(
  purrr::map_chr(state_order, \(s) {
    sample_row(
      dplyr::filter(rti, state == s), state_labels[[s]],
      frame_sizes$frame_n[frame_sizes$state == s]
    )
  }),
  "\\midrule", sample_row(rti, "All", sum(frame_sizes$frame_n))
)

save_table(
  "tab_sample",
  "Sample and filing by state",
  sprintf(
    paste0(
      "Data as of %s. Past day 30: filed by %s, so the 30-day limit in s.7(1) ",
      "has passed. Tamil Nadu is drawn by department $\\times$ tier quotas, ",
      "other states proportionally to department group with a cap."
    ),
    format(as_of, "%d %B %Y"), format(as_of - 30, "%d %B")
  ),
  "lrrrrrrl",
  format_table_row(
    "State", "Frame", "Drawn", "Plain / legal", "Filed", "Filed (\\%)",
    "Past day 30", "Filing window"
  ),
  body
)

# Table: does the letter predict filing or reaching day 30? ----
filing_p_value <- function(applications, outcome) {
  # In Delhi every selected application was filed in both arms.
  if (dplyr::n_distinct(applications[[outcome]]) == 1L) return("")
  format_p_value(fit_lpm(applications, outcome, fe = "block")$p)
}

balance_row <- function(applications, label) {
  plain <- dplyr::filter(applications, legal == 0L)
  legal_letter <- dplyr::filter(applications, legal == 1L)

  format_table_row(
    label, format_count(nrow(applications)),
    format_estimate(100 * mean(plain$filed)),
    format_estimate(100 * mean(legal_letter$filed)),
    filing_p_value(applications, "filed"),
    format_estimate(100 * mean(plain$past30)),
    format_estimate(100 * mean(legal_letter$past30)),
    filing_p_value(applications, "past30")
  )
}

tier_rows <- rti |>
  dplyr::filter(tn) |>
  dplyr::mutate(tier = factor(tier, levels = c("Department", "Head of Department", "Sub Office"))) |>
  dplyr::summarise(
    plain = sum(past30 == 1L & legal == 0L),
    legal_count = sum(past30 == 1L & legal == 1L),
    drawn_share = mean(legal),
    .by = tier
  ) |>
  dplyr::arrange(tier) |>
  purrr::pmap_chr(\(tier, plain, legal_count, drawn_share) {
    total <- plain + legal_count
    format_table_row(
      as.character(tier), format_count(total), format_count(plain), format_count(legal_count), "",
      format_estimate(100 * legal_count / total), format_estimate(100 * drawn_share), ""
    )
  })

body <- c(
  format_table_panel("Panel A. All drawn applications", 8),
  purrr::map_chr(state_order, \(s) balance_row(dplyr::filter(rti, state == s), state_labels[[s]])),
  "\\midrule",
  format_table_panel("Panel B. Tamil Nadu past day 30, by tier", 8),
  format_table_row("", "N", "Plain", "Legal", "", "Legal (\\%)", "Drawn (\\%)", ""),
  tier_rows
)

header <- paste(
  "& & \\multicolumn{3}{c}{Filed (\\%)} & \\multicolumn{3}{c}{Past day 30 (\\%)} \\\\",
  "\\cmidrule(lr){3-5}\\cmidrule(lr){6-8}",
  format_table_row("State", "N", "Plain", "Legal", "$p$", "Plain", "Legal", "$p$")
)

save_table(
  "tab_balance",
  "Does the letter predict who is filed and who has reached day 30?",
  sprintf(
    paste0(
      "Applications filed by %s had at least 30 days of follow-up. ",
      "Panel A shows raw percentages by letter. The $p$-values compare letters within ",
      "randomization blocks using robust standard errors. A blank means the outcome is constant. ",
      "Panel B compares the legal letter share among filings with 30 days of follow-up ",
      "and among all applications drawn in each tier."
    ),
    format(as_of - 30, "%d %B")
  ),
  "lrrrrrrr", header, body
)

# Figure: cumulative filings ----
cum_filings <- filed |>
  dplyr::filter(!is.na(filing_date)) |>
  dplyr::count(state_name, filing_date) |>
  dplyr::group_by(state_name) |>
  dplyr::arrange(filing_date) |>
  dplyr::mutate(cumulative_filings = cumsum(n)) |>
  dplyr::ungroup()

fig_filings <- ggplot2::ggplot(cum_filings, ggplot2::aes(filing_date, cumulative_filings,
  color = state_name,
  linetype = state_name
)) +
  ggplot2::geom_vline(xintercept = as_of - 30, color = ink_2, linewidth = 0.3, linetype = "dotted") +
  ggplot2::annotate("text",
    x = as_of - 31, y = 335, label = "Cutoff for 30 days\nof follow-up", hjust = 1, vjust = 1,
    size = 2.9, color = ink_2, family = "sans", lineheight = 0.95
  ) +
  ggplot2::geom_step(linewidth = 0.8) +
  ggplot2::scale_color_manual(values = state_colors) +
  ggplot2::scale_linetype_manual(values = state_lines) +
  ggplot2::scale_x_date(date_breaks = "2 weeks", date_labels = "%d %b") +
  ggplot2::labs(x = "Filing date", y = "Applications filed (cumulative)") +
  theme_rti()
save_figure(fig_filings, "fig_filings", height = 3.2)

save_figure_note(
  "fig_filings",
  "Cumulative filings by state",
  sprintf(paste0(
    "For %s applications, the filing date comes from the portal ",
    "acknowledgment where one exists, otherwise the RA sheet. Applications ",
    "filed on or before the dotted line have at least 30 days of follow-up."
  ), format_count(nrow(dplyr::filter(filed, !is.na(filing_date)))))
)
