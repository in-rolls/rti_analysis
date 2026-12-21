testthat::test_that("reviewed decisions supersede disagreements regardless of row order", {
  decisions <- read.csv(file.path(root, "data", "hand", "coding_adjudicated.csv"),
    colClasses = "character", na.strings = ""
  )
  first <- read.csv(file.path(root, "data", "hand", "responses_coded.csv"),
    colClasses = "character", na.strings = ""
  )
  decisions <- decisions[decisions$app_id %in% first$app_id, ]
  forward <- apply_decisions(first, decisions)
  backward <- apply_decisions(first, decisions[rev(seq_len(nrow(decisions))), ])
  testthat::expect_identical(forward, backward)
  testthat::expect_equal(forward$disposition[forward$app_id == "TN-276"], "full")
  testthat::expect_equal(forward$clause_cited[forward$app_id == "MH-003"], "none")
  testthat::expect_equal(forward$response_date[forward$app_id == "MH-022"], "2026-10-23")
  testthat::expect_error(apply_decisions(first, rbind(decisions, decisions[1, ])), "Duplicate")
  testthat::expect_error(apply_decisions(first, transform(decisions, field = "typo")), "Unknown field")
  testthat::expect_error(apply_decisions(first, transform(decisions, app_id = "unknown")), "Unknown application")
})

testthat::test_that("later reply content and the cited section come from the same office", {
  replies <- data.frame(
    app_id = "DL-001", response_date = as.Date(c("2026-10-12", "2026-10-05")),
    disposition = c("partial", "denied"), granularity = c("format_c", "none"),
    q3_sec25 = "not_addressed", clause_cited = c("none", "2(f)")
  )
  result <- summarize_later_replies(replies)
  testthat::expect_equal(result$date_later_reply, as.Date("2026-10-05"))
  testthat::expect_equal(result$date_later_info, as.Date("2026-10-12"))
  testthat::expect_equal(result$later_clause, "none")
  testthat::expect_equal(result$later_granularity, "format_c")
  denial <- summarize_later_replies(replies[2, ])
  testthat::expect_true(is.na(denial$date_later_info))
  testthat::expect_equal(denial$later_clause, "2(f)")
})

testthat::test_that("the coding table uses paired records for agreement and final outcomes for counts", {
  ids <- function(file) read.csv(file.path(root, "data", "hand", file))$app_id
  paired <- intersect(ids("responses_coded.csv"), ids("second_coding.csv"))
  agreement <- read.csv(file.path(root, "tabs", "coding_agreement.csv"))
  testthat::expect_identical(unique(agreement$n_pairs), length(paired))

  lines <- readLines(file.path(root, "tabs", "tab_coding.tex"))
  applications <- read_analysis()
  for (code in c("partial", "transferred")) {
    label <- if (code == "partial") "Partial information" else "Transferred"
    row <- lines[startsWith(lines, paste0(label, " &"))]
    counts <- stringr::str_extract_all(row, "[0-9]+")[[1]]
    testthat::expect_equal(as.integer(counts[2]), sum(applications$disposition == code, na.rm = TRUE))
  }
})
