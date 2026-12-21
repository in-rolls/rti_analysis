testthat::test_that("registration matches require one application regardless of number order", {
  index <- new.env(parent = emptyenv())
  add_registration(index, "first", "TN-001")
  add_registration(index, "transfer", "TN-001")
  add_registration(index, "other", "TN-002")

  testthat::expect_identical(match_registration(index, c("", NA, "unknown")), "")
  testthat::expect_identical(match_registration(index, c("first", "transfer", "first")), "TN-001")
  testthat::expect_error(add_registration(index, "first", "TN-002"), "identifies both")
  testthat::expect_error(match_registration(index, c("first", "other")), "multiple applications")
  testthat::expect_error(match_registration(index, c("other", "first")), "multiple applications")
})

testthat::test_that("failed attempts do not displace repeat filings matched by office", {
  events <- read.csv(file.path(root, "data", "derived", "events.csv"), colClasses = "character")
  by_office <- events$kind == "filing_ack" & events$method == "authority_name"
  testthat::expect_true(all(c("KA-025", "KA-062") %in% events$app_id[by_office]))
})
