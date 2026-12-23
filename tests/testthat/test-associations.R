hand <- function(name) {
  readr::read_csv(here::here("data", "hand", name), col_types = readr::cols(.default = "c"))
}

test_that("the associations sample follows its rule and keeps one row per sampled office", {
  cl <- hand("office_caseload.csv")
  replies <- hand("replies.csv")
  levels <- hand("office_level.csv")
  rti <- read_analysis()
  cic_file <- here::here("data", "derived", "cic_quarterly_returns.csv")
  cic <- readr::read_csv(cic_file, col_types = readr::cols(.default = "c"))
  main <- assoc_sample(cl, replies, rti, levels, cic = cic)

  role <- replies$office_role[match(cl$reply_id, replies$reply_id)]
  in_window <- cl$in_period_only == "yes" | offset_window(cl$period_start, cl$period_end)
  rule <- cl$reply_id[role %in% "original" & in_window & !is.na(cl$received)]
  expect_setequal(main$reply_id[main$source == "reply"], rule)
  expect_true(all(main$offset == (main$in_period_only != "yes")))
  ## Offices with only linked returns: four quarters, transfers in counted as received
  from_returns <- main[main$source == "linked returns", ]
  expect_true(all(!from_returns$app_id %in% cl$app_id[cl$reply_id %in% rule]))
  expect_true(all(from_returns$offset))
  expect_false(anyDuplicated(main$app_id) > 0)
  expect_true(all(replies$office_role[match(main$reply_id, replies$reply_id)] == "original"))
  expect_true(all(main$app_id %in% rti$app_id[rti$filed == 1L]))
  expect_false(anyNA(main$kind))
  expect_false(anyNA(main$level))
  expect_true(all(main$share_30[!is.na(main$share_30)] >= 0 & main$share_30[!is.na(main$share_30)] <= 1))
  expect_true(all(main$days_covered >= 0 & main$days_covered <= 365))

  expect_true(all(levels$level %in% c("state", "district", "local")))
  expect_false(anyDuplicated(levels$app_id) > 0)
  expect_setequal(levels$app_id, main$app_id[main$state != "TN"])

  ## Broken once on purpose: a branch row, a duplicate office and a lost join must all be caught
  bad <- cl
  bad_role <- replies
  bad_role$office_role[bad_role$reply_id == main$reply_id[1]] <- "branch"
  expect_false(main$reply_id[1] %in% assoc_sample(cl, bad_role, rti, levels)$reply_id)
  expect_error(assoc_sample(rbind(bad, bad[bad$reply_id == main$reply_id[1], ]), replies, rti, levels), "More than one")
  expect_error(assoc_sample(cl, replies, rti[rti$app_id != main$app_id[1], ], levels), "row count")
  expect_true(offset_window("2025-07-01", "2026-06-30"))
  expect_false(offset_window("2025-04-01", "2026-03-31"))
  expect_false(offset_window("2025-08-01", "2025-12-31"))
})

test_that("kinds, windows and the Poisson helper behave", {
  expect_equal(
    as.character(kind_of(c("Health", "Revenue, land and registration", "Finance, industry and other"))),
    kind_levels[c(1, 2, 4)]
  )
  expect_error(kind_of("Something new"), "Unmapped")
  expect_equal(window_days("2025-08-01", "2026-07-31"), 365)
  expect_equal(window_days("2025-01-01", "2025-07-31"), 0)
  expect_equal(window_days("2026-04-01", "2026-07-31"), 122)

  set.seed(1)
  d <- data.frame(g = factor(rep(c("a", "b"), each = 400)))
  d$received <- stats::rpois(nrow(d), ifelse(d$g == "a", 10, 30))
  fit <- ppml(received ~ g, d)
  expect_equal(unname(exp(fit$b[["gb"]])), 3, tolerance = 0.05)
  expect_true(all(is.finite(fit$se)))
})

test_that("the funnel and volume models count the offices in the sample", {
  d <- read_analysis()
  d <- d[d$filed == 1L, ]
  replies <- hand("replies.csv")
  sample <- assoc_sample(
    hand("office_caseload.csv"), replies, d, hand("office_level.csv"),
    cic = readr::read_csv(
      here::here("data", "derived", "cic_quarterly_returns.csv"), col_types = readr::cols(.default = "c")
    )
  )
  included <- d$app_id %in% sample$app_id
  replied <- !is.na(d$date_reply) | d$app_id %in% replies$app_id
  timely <- !is.na(d$days_reply) & d$days_reply <= 30
  funnel <- readLines(here::here("tabs", "tab_asc_funnel.tex"))
  expect_true(any(startsWith(funnel, sprintf("All & %d & %d & %d &", nrow(d), sum(replied), sum(included)))))
  for (group in list(included, !included)) {
    rate <- sprintf("%.0f\\%%", 100 * mean(timely[group]))
    expect_true(any(grepl(paste0(" ", rate), funnel, fixed = TRUE)))
  }
  volume <- readLines(here::here("tabs", "tab_asc_volume.tex"))
  counts <- strsplit(grep("^Offices &", volume, value = TRUE), " & ", fixed = TRUE)[[1]]
  expect_equal(as.integer(counts[c(2, 8)]), rep(sum(included), 2))
})
