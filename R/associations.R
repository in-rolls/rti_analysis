# Associations among offices that reported their own RTI caseload ----
## Plan: quality_reports/plans/2026-12-20_caseload-associations.md (v3). Exploratory and provisional.

window_start <- as.Date("2025-08-01")
window_end <- as.Date("2026-07-31")

## Four kinds of department, fixed before any model was run (plan v3, decision 4)
kind_levels <- c(
  "Social services", "Law, order and revenue",
  "Infrastructure, local government and agriculture", "Finance and industry"
)
kind_of <- function(function_name) {
  lookup <- c(
    "Health" = 1, "Education" = 1, "Welfare, labour and food" = 1,
    "Police, justice and excise" = 2, "Revenue, land and registration" = 2,
    "Infrastructure and utilities" = 3, "Local government and housing" = 3,
    "Agriculture, cooperatives and environment" = 3, "Finance, industry and other" = 4
  )
  kind <- kind_levels[lookup[function_name]]
  unmapped <- unique(function_name[is.na(kind) & !is.na(function_name)])
  if (length(unmapped) > 0) stop("Unmapped function group: ", paste(unmapped, collapse = ", "))
  factor(kind, levels = kind_levels)
}

## Days of our window that a figure covers
window_days <- function(start, end) {
  start <- pmax(as.Date(start), window_start)
  end <- pmin(as.Date(end), window_end)
  pmax(as.numeric(end - start) + 1, 0)
}

## One row per sampled office: the original office's own figure for our window
assoc_sample <- function(caseload, replies, rti, levels, roles = "original") {
  num <- c("received", "disposed_total", "disposed_30", "rejected", "transferred")
  d <- caseload |>
    dplyr::left_join(dplyr::select(replies, reply_id, office_role), by = "reply_id") |>
    dplyr::filter(office_role %in% roles, in_period_only == "yes", !is.na(received)) |>
    dplyr::mutate(dplyr::across(dplyr::all_of(num), \(x) suppressWarnings(as.numeric(x))))
  ## "Rejections not distinguished" was coded 0: it is not given
  undistinguished <- grepl("not distinguish|not separate", d$note, ignore.case = TRUE) & d$rejected %in% 0
  d$rejected[undistinguished] <- NA
  if (anyDuplicated(d$app_id)) stop("More than one figure for one sampled office")
  n_in <- nrow(d)
  d <- d |>
    dplyr::inner_join(
      dplyr::select(rti, app_id, state, function_name, tier, legal, block, days_reply),
      by = "app_id"
    ) |>
    dplyr::left_join(dplyr::select(levels, app_id, level), by = "app_id")
  if (nrow(d) != n_in) stop("Join to the analysis file changed the row count")
  d |>
    dplyr::mutate(
      kind = kind_of(function_name),
      level = dplyr::if_else(state == "TN",
        dplyr::if_else(tier %in% c("Department", "Head of Department"), "state", "district or below"),
        dplyr::if_else(level == "state", "state", "district or below")
      ),
      state_level = as.integer(level == "state"),
      days_covered = window_days(period_start, period_end),
      share_30 = dplyr::if_else(received > 0, pmin(disposed_30, received) / received, NA_real_),
      capped_30 = !is.na(disposed_30) & disposed_30 > received,
      measure = dplyr::if_else(received_how == "counted", "counted", "stated or summed")
    )
}

## Poisson pseudo-ML with HC2 robust errors (HC1 where a leverage of one makes HC2 undefined)
ppml <- function(formula, data, weights = NULL) {
  data$w_ <- if (is.null(weights)) 1 else weights
  fit <- stats::glm(formula, family = stats::quasipoisson(), data = data, weights = w_)
  v <- sandwich::vcovHC(fit, type = "HC2")
  if (anyNA(diag(v)) || any(!is.finite(diag(v)))) v <- sandwich::vcovHC(fit, type = "HC1")
  list(fit = fit, b = stats::coef(fit), se = sqrt(diag(v)), n = stats::nobs(fit))
}
