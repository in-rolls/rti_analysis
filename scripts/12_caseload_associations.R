# Associations among offices that reported their own RTI caseload (received.pdf; provisional) ----
## Plan v3: quality_reports/plans/2026-12-20_caseload-associations.md. Exploratory: figures were seen first.

chr <- readr::cols(.default = "c")
caseload <- readr::read_csv(here::here("data", "hand", "office_caseload.csv"), col_types = chr)
replies <- readr::read_csv(here::here("data", "hand", "replies.csv"), col_types = chr)
levels_hand <- readr::read_csv(here::here("data", "hand", "office_level.csv"), col_types = chr)
filed <- dplyr::filter(rti, filed == 1L) |>
  dplyr::mutate(kind = kind_of(function_name), replied = !is.na(date_reply) | app_id %in% replies$app_id)

cic <- readr::read_csv(here::here("data", "derived", "cic_quarterly_returns.csv"), col_types = chr)
main <- assoc_sample(caseload, replies, rti, levels_hand, cic = cic)
outside_tn <- dplyr::filter(main, state != "TN")
uncoded <- outside_tn$app_id[is.na(outside_tn$level)]
if (length(uncoded) > 0) stop("Office level not coded: ", paste(uncoded, collapse = ", "))
filed$included <- filed$app_id %in% main$app_id
model_data <- main
## One office alone in a state gives no within-state comparison. Subsets can differ.
within_state <- function(d) dplyr::filter(d, dplyr::n() > 1, .by = state)
ref_kind <- kind_levels[1]
kind_terms <- paste0("kind", kind_levels[-1])
term_labels <- c(setNames(kind_levels[-1], kind_terms), state_level = "State-level office")

## Stage B weights: inclusion among offices that replied to us
repliers <- dplyr::filter(filed, replied) |>
  dplyr::mutate(state_level = as.integer(state == "TN" & tier %in% c("Department", "Head of Department")))
stage_b <- stats::glm(included ~ state + kind + state_level, family = stats::binomial(), data = repliers)
repliers$p_incl <- stats::fitted(stage_b)
model_data$ipw <- 1 / repliers$p_incl[match(model_data$app_id, repliers$app_id)]
stopifnot(all(is.finite(model_data$ipw)))

# Table 1: who is in the sample ----
funnel_row <- function(d, label) {
  format_table_row(
    label, format_count(nrow(d)), format_count(sum(d$replied)), format_count(sum(d$included)),
    sprintf("%.0f", 100 * mean(d$included)), sprintf("%.0f", 100 * sum(d$included) / max(sum(d$replied), 1))
  )
}
body1 <- c(
  format_table_panel("Panel A. By state", 6),
  purrr::map_chr(state_order, \(s) funnel_row(dplyr::filter(filed, state == s), state_labels[[s]])),
  funnel_row(filed, "All"), "\\addlinespace",
  format_table_panel("Panel B. By kind of department", 6),
  purrr::map_chr(kind_levels, \(k) funnel_row(dplyr::filter(filed, kind == k), k))
)
save_table(
  "tab_asc_funnel", "Which offices reported a caseload figure",
  paste(
    "Filed applications. Replied: any reply. In sample: the sampled office's own received figure for August 2025",
    sprintf(
      "to July 2026, or for 12 months starting within two months of it (%d offices, one from its linked returns).",
      sum(main$offset)
    ),
    "Branch and transferee figures are excluded.",
    sprintf(
      "Documented replies in the sample: %.0f\\%% within 30 days, against %.0f\\%% of other filed offices.",
      mean(filed$reply_30[filed$included], na.rm = TRUE),
      mean(filed$reply_30[!filed$included], na.rm = TRUE)
    )
  ),
  "lrrrrr",
  "& Filed & Replied & In sample & \\% of filed & \\% of replied \\\\",
  body1
)

# Table 2: cell counts, kind by state ----
cells <- table(factor(main$kind, kind_levels), factor(main$state, state_order))
level_cells <- table(factor(main$level, c("state", "district or below")), factor(main$state, state_order))
save_table(
  "tab_asc_cells", "Offices in the sample, by kind of department, office level and state",
  paste(
    "Offices in the sample. Office level: Tamil Nadu tiers (department or head of department = state level);",
    "elsewhere coded from the office name and what the figure covers (data/hand/office\\_level.csv),",
    "not yet checked by an RA."
  ),
  "lrrrrrr",
  paste0("& ", paste(state_labels[state_order], collapse = " & "), " & All \\\\"),
  c(
    purrr::map_chr(kind_levels, \(k) format_table_row(k, format_count(c(cells[k, ], sum(cells[k, ]))))),
    "\\addlinespace",
    purrr::map_chr(rownames(level_cells), \(l) {
      format_table_row(paste0("Office level: ", l), format_count(c(level_cells[l, ], sum(level_cells[l, ]))))
    })
  )
)

# Table 3: RTI volume ----
f_main <- received ~ kind + state_level + state
f_nostate <- received ~ kind + state_level
top5 <- utils::head(order(model_data$received, decreasing = TRUE), 5)
fits <- list(
  "Main" = ppml(f_main, model_data),
  "Log OLS" = NULL,
  "No top 5" = ppml(f_main, model_data[-top5, ]),
  "Stated" = ppml(f_main, dplyr::filter(model_data, measure == "stated or summed")),
  "Measure" = ppml(received ~ kind + state_level + state + measure, model_data),
  "Exact window" = ppml(f_main, within_state(dplyr::filter(model_data, !offset, days_covered >= 274))),
  "Weighted" = ppml(f_main, model_data, weights = model_data$ipw),
  "Tamil Nadu" = ppml(f_nostate, dplyr::filter(model_data, state == "TN")),
  "Other states" = ppml(f_main, dplyr::filter(model_data, state != "TN"))
)
ols <- stats::lm(log1p(received) ~ kind + state_level + state, data = model_data)
fits[["Log OLS"]] <- list(
  b = stats::coef(ols), se = sqrt(diag(sandwich::vcovHC(ols, type = "HC2"))), n = stats::nobs(ols), log_ols = TRUE
)
cell_irr <- function(fit, term) {
  if (!term %in% names(fit$b) || is.na(fit$b[[term]])) {
    return(c("", ""))
  }
  b <- fit$b[[term]]
  se <- fit$se[[term]]
  c(sprintf("%.2f", exp(b)), sprintf("[%.2f, %.2f]", exp(b - 1.96 * se), exp(b + 1.96 * se)))
}
body3 <- unlist(purrr::imap(term_labels, function(label, term) {
  vals <- purrr::map(fits, cell_irr, term = term)
  c(
    format_table_row(label, purrr::map_chr(vals, 1)),
    format_table_row("", paste0("{\\scriptsize ", purrr::map_chr(vals, 2), "}"))
  )
}))
body3 <- c(body3, "\\addlinespace", format_table_row("Offices", purrr::map_chr(fits, \(f) format_count(f$n))))
save_table(
  "tab_asc_volume", "RTI volume by kind of department and office level: ratios to social services",
  paste(
    "Poisson pseudo-ML of applications received, state effects, HC2 95\\% intervals;",
    "ratios relative to social services and to district-or-below offices.",
    "Log OLS: exp of coefficients on log(1+received). Drops in turn: 5 largest offices;",
    "figures counted from entries; offset and under-9-month windows.",
    "Weighted: inverse of inclusion among offices that replied.",
    "State comparisons omit states with only one eligible office."
  ),
  paste0(">{\\raggedright\\arraybackslash}p{3.3cm}", strrep("c", length(fits))),
  paste0("& ", paste(names(fits), collapse = " & "), " \\\\"),
  body3,
  size = "\\footnotesize"
)

# Table 4: how much each contrast rests on single offices ----
main_fit <- fits[["Main"]]
loo <- purrr::map(seq_len(nrow(model_data)), \(i) {
  exp(ppml(f_main, within_state(model_data[-i, ]))$b[names(term_labels)])
})
loo <- do.call(rbind, loo)
p_kind <- 2 * stats::pnorm(-abs(main_fit$b[kind_terms] / main_fit$se[kind_terms]))
p_holm <- stats::p.adjust(p_kind, "holm")
body4 <- purrr::map_chr(names(term_labels), function(term) {
  format_table_row(
    term_labels[[term]], sprintf("%.2f", exp(main_fit$b[[term]])),
    sprintf("%.2f--%.2f", min(loo[, term], na.rm = TRUE), max(loo[, term], na.rm = TRUE)),
    format_p_value(if (term %in% kind_terms) p_kind[[term]] else NA),
    format_p_value(if (term %in% kind_terms) p_holm[[term]] else NA)
  )
})
save_table(
  "tab_asc_influence", "How far the volume ratios rest on single offices",
  paste(
    "Main column of the volume table.",
    "Leave one out: the smallest and largest ratio when each office is dropped in turn.",
    "Holm: adjusted over the three kind contrasts, fixed before estimation."
  ),
  "lrrrr",
  "& Ratio & Leave one out & p & Holm p \\\\",
  body4
)

# Figure: volume by kind, one dot per office ----
fig_kind <- main |>
  dplyr::mutate(
    kind = forcats::fct_rev(forcats::fct_relabel(kind, \(x) stringr::str_wrap(x, 24))),
    state = factor(state_labels[state], state_labels[state_order])
  ) |>
  ggplot2::ggplot(ggplot2::aes(received + 1, kind)) +
  ggplot2::geom_point(
    ggplot2::aes(color = state, shape = level),
    position = ggplot2::position_jitter(width = 0, height = 0.18, seed = seed), size = 1.8, alpha = 0.8
  ) +
  ggplot2::stat_summary(fun = stats::median, geom = "point", shape = 124, size = 6) +
  ggplot2::scale_x_log10(labels = scales::label_comma()) +
  ggplot2::labs(
    x = "Applications received, Aug 2025 to Jul 2026 (log scale)",
    y = NULL, color = NULL, shape = NULL
  ) +
  theme_rti() +
  ggplot2::guides(color = ggplot2::guide_legend(nrow = 1), shape = ggplot2::guide_legend(nrow = 1)) +
  ggplot2::theme(legend.position = "bottom", legend.box = "vertical", legend.text = ggplot2::element_text(size = 8))
save_figure(fig_kind, "fig_asc_volume", height = 3.8)
save_figure_note(
  "fig_asc_volume", "Applications received, by kind of department",
  paste(
    "One dot per office in the sample; vertical bars mark the median.",
    "Provisional: model-coded figures, not yet checked by an RA."
  )
)

# Table 5: how offices handle their caseload ----
frac <- stats::glm(share_30 ~ kind + state,
  family = stats::quasibinomial(),
  data = within_state(dplyr::filter(model_data, !is.na(share_30))), weights = received
)
frac_v <- sandwich::vcovHC(frac, type = "HC1")
handle_row <- function(d, label, term = NULL) {
  d30 <- dplyr::filter(d, !is.na(share_30))
  dr <- dplyr::filter(d, !is.na(rejected), received > 0)
  dt <- dplyr::filter(d, !is.na(transferred), received > 0)
  or <- if (is.null(term)) {
    ""
  } else if (term == "") {
    "ref."
  } else {
    b <- stats::coef(frac)[[term]]
    s <- sqrt(frac_v[term, term])
    sprintf("%.1f [%.1f, %.1f]", exp(b), exp(b - 1.96 * s), exp(b + 1.96 * s))
  }
  format_table_row(
    label, format_count(nrow(d)), format_count(nrow(d30)),
    sprintf("%.0f", 100 * sum(pmin(d30$disposed_30, d30$received)) / sum(d30$received)),
    sprintf("%.0f", 100 * mean(d30$share_30)), or,
    sprintf("%.1f (%d)", 100 * sum(dr$rejected) / sum(dr$received), nrow(dr)),
    sprintf("%.1f (%d)", 100 * sum(dt$transferred) / sum(dt$received), nrow(dt))
  )
}
body5 <- c(
  purrr::map2_chr(kind_levels, c("", kind_terms), \(k, t) handle_row(dplyr::filter(main, kind == k), k, t)),
  "\\addlinespace", handle_row(main, "All")
)
save_table(
  "tab_asc_handling", "How offices that reported handle their caseload",
  paste(
    "30 days: offices with the figure; pooled is total disposed in 30 days over total received (capped at received);",
    "mean is the average office share. Odds ratio: fractional logit weighted by received, state effects, HC1.",
    "Rejected and transferred: pooled \\%, offices in brackets. Odds ratios omit states with one eligible office."
  ),
  "lrrrrcrr",
  paste(
    "& & \\multicolumn{4}{c}{Disposed within 30 days} & Rejected & Transferred \\\\",
    "\\cmidrule(lr){3-6} & Offices & Offices & Pooled \\% & Mean \\% & Odds ratio [95\\% CI] &",
    "\\% (offices) & \\% (offices) \\\\"
  ),
  body5,
  size = "\\footnotesize"
)

# Table 6: reported speed against speed with us ----
speed <- dplyr::filter(main, !is.na(share_30), !is.na(days_reply))
tau_row <- function(d, label) {
  if (nrow(d) < 4 || length(unique(d$share_30)) < 2) {
    return(format_table_row(label, format_count(nrow(d)), "", ""))
  }
  ct <- suppressWarnings(stats::cor.test(d$share_30, d$days_reply, method = "kendall", exact = FALSE))
  format_table_row(label, format_count(nrow(d)), sprintf("%.2f", ct$estimate), format_p_value(ct$p.value))
}
taus <- purrr::map(split(speed, speed$state), \(d) {
  if (nrow(d) < 4 || length(unique(d$share_30)) < 2) {
    return(NULL)
  }
  c(n = nrow(d), tau = suppressWarnings(stats::cor(d$share_30, d$days_reply, method = "kendall")))
}) |>
  purrr::compact()
taus <- do.call(rbind, taus)
pooled_tau <- stats::weighted.mean(taus[, "tau"], taus[, "n"])
body6 <- c(
  purrr::map_chr(
    intersect(state_order, unique(speed$state)),
    \(s) tau_row(dplyr::filter(speed, state == s), state_labels[[s]])
  ),
  format_table_row("Pooled within state", format_count(sum(taus[, "n"])), sprintf("%.2f", pooled_tau), ""),
  "\\addlinespace",
  purrr::map_chr(
    c("counted", "stated or summed"),
    \(m) tau_row(dplyr::filter(speed, measure == m), paste("Measure:", m))
  )
)
save_table(
  "tab_asc_speed", "Do offices that report faster disposal answer us faster?",
  paste(
    "Kendall's tau between an office's reported share disposed within 30 days and its days to reply to us.",
    "A negative tau means offices reporting faster disposal answered us sooner. Pooled: weighted by offices.",
    "Many offices report 100\\%; reporters were mostly fast with us, so the range is narrow."
  ),
  "lrrr",
  "& Offices & Kendall's $\\tau$ & p \\\\",
  body6
)

# Table 7: did the letter change which offices reported? ----
set.seed(seed)
ri_stat <- function(legal_arm) {
  inc <- filed$included
  mean(log1p(main$received[match(filed$app_id[inc & legal_arm == 1], main$app_id)])) -
    mean(log1p(main$received[match(filed$app_id[inc & legal_arm == 0], main$app_id)]))
}
observed <- ri_stat(filed$legal)
draws <- replicate(ri_draws, ri_stat(stats::ave(filed$legal, filed$block, FUN = \(x) x[sample.int(length(x))])))
ri_p <- mean(abs(draws) >= abs(observed))
arm_row <- function(arm, label) {
  d <- main[main$legal == arm, ]
  format_table_row(
    label, format_count(nrow(d)), format_count(round(stats::median(d$received))),
    sprintf("%.2f", mean(log1p(d$received)))
  )
}
save_table(
  "tab_asc_letter", "Reporters' volume by letter",
  paste(
    "Caseload was fixed before we wrote, so the letter cannot change it;",
    "a gap would mean it changed which offices reported.",
    sprintf("Difference in mean log(1+received), legal minus plain: %.2f; randomisation p = %.2f", observed, ri_p),
    sprintf("(%s draws, letter permuted within blocks among filed applications). Low power.", format_count(ri_draws))
  ),
  "lrrr",
  "& Offices & Median received & Mean log(1+received) \\\\",
  c(arm_row(0, "Plain letter"), arm_row(1, "Legal-salience letter"))
)
