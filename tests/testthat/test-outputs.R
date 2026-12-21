project_file <- function(...) file.path(root, ...)
applications <- read_analysis()

testthat::test_that("every exhibit has a note within the length limit", {
  exhibits <- c(
    list.files(project_file("tabs"), "^tab_.*\\.tex$", full.names = TRUE),
    list.files(project_file("figs"), "\\.tex$", full.names = TRUE)
  )
  for (f in exhibits) {
    note <- grep("\\\\textit\\{Notes:\\}", readLines(f), value = TRUE)
    testthat::expect_length(note, 1L)
    testthat::expect_lte(nchar(sub(".*\\\\textit\\{Notes:\\} ", "", note)), note_limit)
  }
})

testthat::test_that("every figure was written", {
  figures <- sub("\\.tex$", ".pdf", list.files(project_file("figs"), "\\.tex$", full.names = TRUE))
  testthat::expect_length(figures, 6L)
  testthat::expect_true(all(file.exists(figures)))
})

testthat::test_that("headline counts agree with the analysis file", {
  headline <- read.csv(project_file("tabs", "headline_numbers.csv"))
  e <- applications[applications$past30 == 1, ]
  testthat::expect_equal(headline$n[headline$sample == "ALL"], nrow(e))
  testthat::expect_equal(headline$any_30[headline$sample == "ALL"], sum(e$any_30 == 100))
  testthat::expect_equal(headline$reply_30[headline$sample == "ALL"], sum(e$reply_30 == 100))
  testthat::expect_equal(headline$info_30[headline$sample == "ALL"], sum(e$info_30 == 100))
  testthat::expect_equal(sum(headline$n[headline$sample != "ALL"]), nrow(e))
})

testthat::test_that("the main estimate reproduces by hand within Tamil Nadu strata", {
  main <- read.csv(project_file("tabs", "main_effects.csv"))
  tn <- applications[applications$past30 == 1 & applications$state == "TN", ]
  tn <- tn[ave(tn$legal, tn$block, FUN = length) > 1, ]
  by_hand <- lm(any_30 ~ legal + factor(block), data = tn)
  testthat::expect_equal(
    main$b[main$sample == "Tamil Nadu"], unname(coef(by_hand)["legal"]),
    tolerance = 1e-8
  )
  testthat::expect_equal(main$n[main$sample == "Tamil Nadu"], nrow(tn))
})

testthat::test_that("paper macros reproduce computed counts and response rates", {
  macros <- readLines(project_file("tabs", "macros.tex"))
  rates <- read.csv(project_file("tabs", "response_by_state.csv"))
  expected <- sprintf("\\newcommand{\\rtinfiled}{%s}", format_count(sum(applications$filed)))
  testthat::expect_true(expected %in% macros)
  expected <- sprintf(
    "\\newcommand{\\rtiinfoextg}{%.1f}",
    rates$info[rates$sample == "All excl. Telangana"]
  )
  testthat::expect_true(expected %in% macros)
  testthat::expect_false(any(grepl("@@", macros, fixed = TRUE)))
})

testthat::test_that("macro names are valid and collisions stop generation", {
  path <- tempfile(fileext = ".tex")
  on.exit(unlink(path))
  write_macros(c(n_past30 = "455", as_of = "29 October 2026"), path)
  testthat::expect_equal(readLines(path), c(
    "\\newcommand{\\rtinpastthirty}{455}",
    "\\newcommand{\\rtiasof}{29 October 2026}"
  ))
  testthat::expect_error(write_macros(c(a_b = "1", ab = "2"), path))
})

testthat::test_that("the filing table compares legal shares within the same Tamil Nadu tier", {
  rows <- readLines(project_file("tabs", "tab_balance.tex"))
  tamil_nadu <- subset(applications, state == "TN")
  for (tier_name in unique(tamil_nadu$tier)) {
    drawn <- subset(tamil_nadu, tier == tier_name)
    mature <- subset(drawn, filed == 1 & filing_date <= as_of - 30)
    row <- rows[startsWith(rows, paste0(tier_name, " &"))]
    values <- scan(text = gsub("[^0-9.]+", " ", row), quiet = TRUE)
    expected <- c(
      nrow(mature), sum(mature$legal == 0), sum(mature$legal == 1),
      round(100 * mean(mature$legal), 1), round(100 * mean(drawn$legal), 1)
    )
    testthat::expect_equal(values, expected)
  }
})

testthat::test_that("Telangana portal coverage excludes unpaid attempts and counts each filing once", {
  filings <- subset(applications, state == "TG" & filed == 1)
  macros <- readLines(project_file("tabs", "macros.tex"))
  counts <- c(
    tgfiled = nrow(filings),
    tgcovered = sum(filings$n_status_pages > 0),
    tgmissing = sum(filings$n_status_pages == 0)
  )
  for (key in names(counts)) {
    command <- sprintf("\\newcommand{\\rti%s}{%d}", key, counts[[key]])
    testthat::expect_true(command %in% macros)
  }
})

testthat::test_that("state response rates match events dated within 30 days of filing", {
  rates <- read.csv(project_file("tabs", "response_by_state.csv"))
  for (code in state_order) {
    filings <- subset(applications, state == code & filed == 1 & filing_date <= as_of - 30)
    row <- rates[rates$sample == state_labels[[code]], ]
    testthat::expect_equal(row$n, nrow(filings))
    for (event in c("any", "reply", "info")) {
      dates <- filings[[paste0("date_", event)]]
      observed <- !is.na(dates) & dates <= filings$filing_date + 30
      testthat::expect_equal(row[[event]], 100 * mean(observed))
    }
  }
})

testthat::test_that("the citation panel counts mixed citations and letters preceding a later answer", {
  content <- readLines(project_file("tabs", "tab_content.tex"))
  counts <- function(label) {
    row <- content[startsWith(content, paste0("\\quad ", label, " &"))]
    as.integer(strsplit(row, " & ", fixed = TRUE)[[1]][2:4])
  }

  # DL-009 also cites 7(9). MH-005 supplied information after citing 6(3).
  testthat::expect_equal(counts("Transfer, s.6(3)"), c(0, 7, 7))
  testthat::expect_equal(counts("Sections 2(f) or 7(9)"), c(12, 8, 20))
  testthat::expect_equal(counts("None cited"), c(46, 127, 173))
})

testthat::test_that("call totals use the call log and only filings by RA2 and RA4", {
  calls <- read.csv(project_file("data", "hand", "phone_calls.csv"))
  calls <- subset(calls, call_date == "" | call_date <= as.character(as_of))
  filings <- subset(applications, filed == 1 & assigned_ra %in% c("RA2", "RA4"))
  testthat::expect_true(all(calls$app_id %in% filings$app_id))

  rows <- readLines(project_file("tabs", "tab_calls.tex"))
  total <- rows[startsWith(rows, "All & ")]
  values <- scan(text = gsub("[^0-9.]+", " ", total), quiet = TRUE)
  by_letter <- function(letter) {
    ids <- filings$app_id[filings$treatment == letter]
    c(sum(ids %in% calls$app_id), length(ids))
  }
  called <- length(unique(calls$app_id))
  testthat::expect_equal(values, c(
    nrow(filings), called, round(100 * called / nrow(filings), 1),
    by_letter("plain"), by_letter("legal_salience")
  ))
})
