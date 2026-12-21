# Table: response at day 30 by state ----
tn_frame <- readr::read_csv(here::here("data", "derived", "tn_frame_tiers.csv"), show_col_types = FALSE)

response_rates <- function(applications, label) {
  interval <- compute_wilson_interval(sum(applications$any_30 == 100), nrow(applications))
  dplyr::tibble(
    sample = label,
    n = nrow(applications),
    any = mean(applications$any_30),
    reply = mean(applications$reply_30),
    info = mean(applications$info_30),
    lower = interval$lo,
    upper = interval$hi
  )
}

# Use the portal's tier shares because the sample oversamples higher offices.
tier_rates <- eligible |>
  dplyr::filter(tn) |>
  dplyr::summarise(
    n = dplyr::n(),
    response = mean(any_30),
    reply = mean(reply_30),
    info = mean(info_30),
    .by = tier
  ) |>
  dplyr::inner_join(tn_frame, by = "tier", relationship = "one-to-one", unmatched = "error") |>
  dplyr::mutate(weight = frame_n / sum(frame_n))

weighted_rate <- sum(tier_rates$weight * tier_rates$response)
weighted_se <- with(tier_rates, sqrt(sum(weight^2 * response * (100 - response) / n)))
adjusted <- dplyr::tibble(
  sample = "Tamil Nadu, adjusted for office level",
  n = NA_integer_,
  any = weighted_rate,
  reply = sum(tier_rates$weight * tier_rates$reply),
  info = sum(tier_rates$weight * tier_rates$info),
  lower = max(weighted_rate - 1.96 * weighted_se, 0),
  upper = min(weighted_rate + 1.96 * weighted_se, 100)
)

state_rates <- state_order |>
  purrr::map(\(code) response_rates(dplyr::filter(eligible, state == code), state_labels[[code]])) |>
  purrr::list_rbind()

pooled_rates <- dplyr::bind_rows(
  response_rates(eligible, "All states"),
  response_rates(dplyr::filter(eligible, state != "TG"), "All excl. Telangana")
)

response_by_state <- dplyr::bind_rows(state_rates, adjusted, pooled_rates) |>
  dplyr::select(-lower, -upper)
readr::write_csv(response_by_state, file.path(paths$tables, "response_by_state.csv"))

state_row <- function(sample, n, any, reply, info, lower, upper) {
  format_table_row(
    sample, format_count(n), format_estimate(any), format_interval(lower, upper),
    format_estimate(reply), format_estimate(info)
  )
}

adjusted$sample <- "\\quad Adjusted$^a$"
state_rows <- append(
  purrr::pmap_chr(state_rates, state_row),
  purrr::pmap_chr(adjusted, state_row),
  after = match("TN", state_order)
)
body <- c(state_rows, "\\midrule", purrr::pmap_chr(pooled_rates, state_row))

save_table(
  "tab_response_state",
  "Response within 30 days of filing, by state (\\%)",
  paste0(
    "Each application had at least 30 days of follow-up. Responses include transfers and fee demands. ",
    "Replies exclude transfers. Information includes full and partial answers. ",
    "Portal replies can go unobserved when status pages are missing. ",
    "$^a$Weighted to match office-level ",
    "shares in the portal list; no adjustment for departments or filing dates. ",
    "95\\% intervals: Wilson for unadjusted rates, normal for adjusted rates."
  ),
  "lrrcrr",
  format_table_row("State", "N", "Any response", "95\\% CI", "Reply", "Information supplied"),
  body
)

# Table: response at day 30 by letter ----
letter_row <- function(applications, label) {
  plain <- dplyr::filter(applications, legal == 0L)
  legal_letter <- dplyr::filter(applications, legal == 1L)
  plain_rate <- mean(plain$any_30)
  legal_rate <- mean(legal_letter$any_30)
  fisher_p <- fisher.test(table(applications$legal, applications$any_30 == 100))$p.value

  format_table_row(
    label, format_count(nrow(plain)), format_estimate(plain_rate),
    format_count(nrow(legal_letter)), format_estimate(legal_rate),
    format_estimate(legal_rate - plain_rate), format_p_value(fisher_p)
  )
}

body <- c(
  purrr::map_chr(state_order, \(s) letter_row(dplyr::filter(eligible, state == s), state_labels[[s]])),
  "\\midrule",
  letter_row(eligible, "All states"),
  letter_row(dplyr::filter(eligible, state != "TG"), "All excl. Telangana")
)

header <- paste(
  "& \\multicolumn{2}{c}{Plain} & \\multicolumn{2}{c}{Legal salience} & & \\\\",
  "\\cmidrule(lr){2-3}\\cmidrule(lr){4-5}",
  format_table_row("State", "N", "\\%", "N", "\\%", "Difference", "Fisher $p$")
)

save_table(
  "tab_response_letter",
  "Any response within 30 days, by letter (raw comparison)",
  paste0(
    "Applications past day 30. Legal salience: the letter adds the s.7(1) ",
    "deadline and s.20 penalties to the plain request. Any response: any ",
    "office action, including a transfer or fee demand. Raw differences in ",
    "percentage points; the Tamil Nadu row is confounded with tier. Interim, ",
    "unregistered look."
  ),
  "lrrrrrr", header, body
)

# Table: speed ----
speed_cols <- c(7, 14, 21, 30, 45)

speed_row <- function(applications, label, what) {
  cells <- purrr::map_chr(speed_cols, \(h) {
    x <- applications[[paste0("any_", h)]]
    x <- x[!is.na(x)]
    if (what == "share") ifelse(length(x) >= 10, format_estimate(mean(x)), "") else format_count(length(x))
  })
  med <- if (what == "share") {
    median_days <- median(applications$days_any, na.rm = TRUE)
    format_count(as.integer(round(median_days)))
  } else {
    format_count(sum(!is.na(applications$days_any)))
  }
  format_table_row(label, cells, med)
}

speed_body <- function(what) {
  c(
    purrr::map_chr(state_order, \(s) speed_row(dplyr::filter(filed, state == s), state_labels[[s]], what)),
    speed_row(dplyr::filter(filed, state != "TG"), "All excl. Telangana", what)
  )
}

body <- c(
  format_table_panel("Panel A. Any response by this day (\\%)", 7), speed_body("share"),
  format_table_panel("Panel B. Applications exposed at least this long (N)", 7), speed_body("n")
)

header <- paste(
  "& \\multicolumn{5}{c}{Days since filing} & \\multicolumn{1}{c}{Responders:} \\\\",
  "\\cmidrule(lr){2-6}",
  format_table_row("State", speed_cols, "median days / N")
)

save_table(
  "tab_speed",
  "How fast offices respond",
  paste0(
    "All dated filings; each column uses only applications filed at least that ",
    "long ago, so shares need not rise. Any response: any office action, ",
    "including a transfer or fee demand. Blank: fewer than 10 applications. ",
    "Last column: median days (Panel A), responders (Panel B)."
  ),
  "lrrrrrr", header, body
)

# Table: tier and filing cohort ----
cut_row <- function(applications, label, h, min_n = 0) {
  n <- sum(!is.na(applications[[paste0("any_", h)]]))
  rate <- \(y) if (n < min_n) "" else format_estimate(mean(applications[[paste0(y, "_", h)]], na.rm = TRUE))
  format_table_row(label, format_count(n), rate("any"), rate("reply"), rate("info"))
}

tier_body <- purrr::map_chr(
  c("Department", "Head of Department", "Sub Office"),
  \(t) cut_row(dplyr::filter(eligible, tn, tier == t), t, 30)
)

cohort_body <- filed |>
  dplyr::filter(exposure >= 14) |>
  dplyr::mutate(
    state = factor(state, levels = state_order),
    cohort = pmax("2026-09", filing_month)
  ) |>
  tidyr::nest(.by = c(state, cohort)) |>
  dplyr::arrange(state, cohort) |>
  purrr::pmap_chr(\(state, cohort, data) {
    period <- if (cohort == "2026-09") {
      "filed by 30 September"
    } else {
      format(min(data$filing_date), "filed in %B")
    }
    cut_row(data, paste(state_labels[[as.character(state)]], period, sep = ", "), 14, min_n = 10)
  })

body <- c(
  format_table_panel("Panel A. Tamil Nadu by tier, by day 30", 5), tier_body,
  format_table_panel("Panel B. By filing cohort, by day 14", 5), cohort_body
)

save_table(
  "tab_cuts",
  "Response by Tamil Nadu tier and by filing cohort (\\%)",
  sprintf(
    paste0(
      "Any response: any office action, including a transfer or fee demand. ",
      "Reply: excludes transfers. Information supplied: coded full or partial. ",
      "Panel A: past day 30, from only %d of 40 departments because of filing ",
      "order. Panel B: filed at least 14 days ago; blank cells have fewer than ",
      "10 applications."
    ),
    dplyr::n_distinct(eligible$dept[eligible$tn])
  ),
  "lrrrr",
  format_table_row("Group", "N", "Any response", "Reply", "Information supplied"),
  body
)

# Table: filer group ----
## Only RA2 and RA4 could take phone calls, and they are one person, so this contrast bundles
## phone reachability with the filer's name and postal address.
filer_row <- function(applications, label) {
  model <- fixest::feols(any_30 ~ phone_filer | block, data = applications, vcov = "hetero", fixef.rm = "singleton")
  unreachable <- dplyr::filter(applications, phone_filer == 0L)
  reachable <- dplyr::filter(applications, phone_filer == 1L)
  format_table_row(
    label, format_count(nrow(unreachable)), format_estimate(mean(unreachable$any_30)),
    format_count(nrow(reachable)), format_estimate(mean(reachable$any_30)),
    format_estimate(coef(model)[["phone_filer"]]), format_standard_error(fixest::se(model)[["phone_filer"]])
  )
}

body <- c(
  purrr::map_chr(state_order, \(s) filer_row(dplyr::filter(eligible, state == s), state_labels[[s]])),
  "\\midrule",
  filer_row(eligible, "All states"),
  filer_row(dplyr::filter(eligible, state != "TG"), "All excl. Telangana")
)

header <- paste(
  paste0(
    "& \\multicolumn{2}{c}{RA1 and RA3} & \\multicolumn{2}{c}{RA2 and RA4} & ",
    "\\multicolumn{2}{c}{Within block} \\\\"
  ),
  "\\cmidrule(lr){2-3}\\cmidrule(lr){4-5}\\cmidrule(lr){6-7}",
  format_table_row("State", "N", "\\%", "N", "\\%", "Difference", "(SE)")
)

save_table(
  "tab_filer",
  "Any response within 30 days, by filer group",
  paste0(
    "Applications past day 30. Any response: any office action, including a ",
    "transfer or fee demand. Only RA2 and RA4 could receive calls and both are ",
    "one person, so this bundles phone with name and address. Difference: ",
    "coefficient on RA2/RA4 with block fixed effects and robust SE, in ",
    "percentage points."
  ),
  "lrrrrrr", header, body
)

# Figure: Kaplan-Meier by state ----
km_state <- compute_response_curve(filed, "state_name") |>
  dplyr::mutate(group = factor(group, levels = state_labels))

fig_km_state <- ggplot2::ggplot(km_state, ggplot2::aes(day, cum, color = group, linetype = group)) +
  ggplot2::geom_vline(xintercept = 30, color = ink_2, linewidth = 0.3, linetype = "dotted") +
  ggplot2::geom_step(linewidth = 0.8) +
  ggplot2::scale_color_manual(values = state_colors) +
  ggplot2::scale_linetype_manual(values = state_lines) +
  ggplot2::scale_x_continuous(breaks = seq(0, 60, 10), limits = c(0, NA)) +
  ggplot2::scale_y_continuous(limits = c(0, NA), expand = ggplot2::expansion(mult = c(0, 0.04))) +
  ggplot2::labs(x = "Days since filing", y = "Cumulative share responding (%)") +
  theme_rti()
save_figure(fig_km_state, "fig_km_state")

save_figure_note(
  "fig_km_state",
  "Time to first response, by state",
  sprintf(
    paste0(
      "Kaplan-Meier estimates of time to any response (any office action, ",
      "including a transfer or fee demand), all %s dated filings, censored at ",
      "%s. Curves stop when fewer than 10 applications remain at risk. ",
      "The dotted line marks day 30. Automatic deemed refusals in Telangana do not count as responses."
    ),
    format_count(sum(!is.na(filed$km_time))), format(as_of, "%d %B")
  )
)

# Figure: Kaplan-Meier by letter ----
km_letter <- purrr::imap_dfr(samples, \(f, nm) {
  f(filed) |>
    dplyr::mutate(arm = factor(dplyr::if_else(legal == 1L, "Legal salience", "Plain"),
      levels = names(arm_colors)
    )) |>
    compute_response_curve("arm") |>
    dplyr::mutate(panel = nm)
}) |>
  dplyr::mutate(
    panel = factor(panel, levels = names(samples)),
    group = factor(group, levels = names(arm_colors))
  )

fig_km_letter <- ggplot2::ggplot(km_letter, ggplot2::aes(day, cum, color = group, linetype = group, fill = group)) +
  ggplot2::geom_vline(xintercept = 30, color = ink_2, linewidth = 0.3, linetype = "dotted") +
  ggplot2::geom_ribbon(ggplot2::aes(ymin = lo, ymax = hi), alpha = 0.10, color = NA) +
  ggplot2::geom_step(linewidth = 0.7) +
  ggplot2::facet_wrap(~panel, nrow = 1) +
  ggplot2::scale_color_manual(values = arm_colors) +
  ggplot2::scale_fill_manual(values = arm_colors) +
  ggplot2::scale_linetype_manual(values = arm_lines) +
  ggplot2::scale_x_continuous(breaks = seq(0, 60, 20)) +
  ggplot2::scale_y_continuous(limits = c(0, NA), expand = ggplot2::expansion(mult = c(0, 0.04))) +
  ggplot2::labs(x = "Days since filing", y = "Cumulative share responding (%)") +
  theme_rti()
save_figure(fig_km_letter, "fig_km_letter", height = 3.0)

save_figure_note(
  "fig_km_letter",
  "Time to first response, by letter",
  paste0(
    "Kaplan-Meier estimates of time to any response (any office action, ",
    "including a transfer or fee demand) with 95\\% bands, all filings, raw, ",
    "so the Tamil Nadu panel is confounded with tier. Legal salience: the ",
    "letter adds the s.7(1) deadline and s.20 penalties. Excl. Telangana: ",
    "Karnataka, Delhi and Maharashtra. Dotted line: day 30."
  )
)

# Figure: outcomes among those past day 30 ----
outcome_colors <- c(
  "Full information" = "#155a9e", "Partial information" = "#6aa6e8", "Fee demanded" = "#eda100",
  "Denied" = "#8f2d56", "Returned" = "#eb6834", "Transferred" = "#6250d6",
  "Reply, not yet coded" = "#9a9892", "No response" = "#e8e7e3"
)

outcome_shares <- eligible |>
  dplyr::count(state_name, outcome, .drop = FALSE) |>
  dplyr::group_by(state_name) |>
  dplyr::mutate(
    share = 100 * n / sum(n), total = sum(n),
    outcome = factor(outcome, levels = names(outcome_colors))
  ) |>
  dplyr::arrange(outcome, .by_group = TRUE) |>
  dplyr::mutate(mid = cumsum(share) - share / 2) |>
  dplyr::ungroup() |>
  dplyr::mutate(
    state_lab = sprintf("%s (%d)", state_name, total),
    state_lab = forcats::fct_rev(factor(state_lab, levels = unique(state_lab[order(state_name)])))
  )

fig_outcomes <- ggplot2::ggplot(outcome_shares, ggplot2::aes(share, state_lab, fill = outcome)) +
  ggplot2::geom_col(
    width = 0.62, color = "white", linewidth = 0.4,
    position = ggplot2::position_stack(reverse = TRUE)
  ) +
  ggplot2::geom_text(
    data = dplyr::filter(outcome_shares, share >= 8), inherit.aes = FALSE,
    ggplot2::aes(
      x = mid, y = state_lab, label = sprintf("%.0f", share),
      color = outcome %in% c("Full information", "Denied", "Transferred")
    ),
    size = 2.8, family = "sans", show.legend = FALSE
  ) +
  ggplot2::scale_color_manual(values = c(`TRUE` = "white", `FALSE` = ink), guide = "none") +
  ggplot2::scale_fill_manual(values = outcome_colors, guide = ggplot2::guide_legend(nrow = 2, byrow = TRUE)) +
  ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = c(0, 0.01))) +
  ggplot2::labs(x = "Share of applications past day 30 (%)", y = NULL) +
  theme_rti() +
  ggplot2::theme(
    panel.grid.major.y = ggplot2::element_blank(),
    panel.grid.major.x = ggplot2::element_line(color = grid, linewidth = 0.3),
    axis.line.x = ggplot2::element_blank(),
    legend.key.width = ggplot2::unit(0.8, "lines"), legend.key.height = ggplot2::unit(0.7, "lines")
  )
save_figure(fig_outcomes, "fig_outcomes", height = 2.9)

save_figure_note(
  "fig_outcomes",
  "What has come back so far, by state",
  sprintf(paste0(
    "Applications past day 30, status as of %s, whenever the reply came. N in ",
    "parentheses. Segments of 8\\%% or more are labeled. ",
    "No response means no recorded office action. Some portal replies may be missing."
  ), format(as_of, "%d %B"))
)

# Figure: response by government function ----
function_rates <- eligible |>
  dplyr::filter(state != "TG") |>
  dplyr::group_by(function_name) |>
  dplyr::summarise(n = dplyr::n(), k = sum(any_30 == 100), rate = 100 * k / n, .groups = "drop") |>
  dplyr::mutate(
    lo = compute_wilson_interval(k, n)$lo, hi = compute_wilson_interval(k, n)$hi,
    lab = sprintf("%s (%d)", function_name, n),
    lab = forcats::fct_reorder(lab, rate)
  )

fig_function <- ggplot2::ggplot(function_rates, ggplot2::aes(rate, lab)) +
  ggplot2::geom_linerange(ggplot2::aes(xmin = lo, xmax = hi), color = "#2a78d6", linewidth = 0.6) +
  ggplot2::geom_point(color = "#2a78d6", size = 2) +
  ggplot2::scale_x_continuous(limits = c(0, NA), expand = ggplot2::expansion(mult = c(0, 0.03))) +
  ggplot2::labs(x = "Any response within 30 days (%)", y = NULL) +
  theme_rti() +
  ggplot2::theme(
    panel.grid.major.y = ggplot2::element_line(color = grid, linewidth = 0.3),
    panel.grid.major.x = ggplot2::element_line(color = grid, linewidth = 0.3)
  )
save_figure(fig_function, "fig_function", height = 3.0)

save_figure_note(
  "fig_function",
  "Any response within 30 days, by government function",
  paste0(
    "Applications past day 30, excluding Telangana. N in parentheses; bars are ",
    "Wilson 95\\% intervals. Any response: any office action, including a ",
    "transfer or fee demand. Function is keyword-coded from department and ",
    "office names (crosswalk in data/derived/). Pooled across states, so state ",
    "differences are not removed."
  )
)

# Headline numbers, for independent checking ----
## legal_any comes first: summarise() evaluates in order, and any_30 is overwritten by its count
## below
summarise_headline <- function(applications) {
  applications |> dplyr::summarise(
    n = dplyr::n(), legal_n = sum(legal), legal_any = sum(any_30 == 100 & legal == 1),
    any_30 = sum(any_30 == 100), reply_30 = sum(reply_30 == 100), info_30 = sum(info_30 == 100),
    .groups = "drop"
  )
}
headline <- dplyr::bind_rows(
  eligible |> dplyr::group_by(sample = state) |> summarise_headline(),
  eligible |> dplyr::mutate(sample = "ALL") |> dplyr::group_by(sample) |> summarise_headline()
)
readr::write_csv(headline, file.path(paths$tables, "headline_numbers.csv"))
