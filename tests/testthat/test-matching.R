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

testthat::test_that("reviewed matches must uniquely link known messages to issued applications", {
  review <- data.frame(message_id = "message", app_id = "TN-001")
  check <- function(rows) check_message_matches(rows, "message", c("TN-001", "TN-002"))
  testthat::expect_invisible(check(review))
  conflict <- transform(review, app_id = "TN-002")
  testthat::expect_error(check(rbind(review, conflict)), "Duplicate message")
  testthat::expect_error(check(rbind(conflict, review)), "Duplicate message")
  testthat::expect_error(check(transform(review, app_id = "TN-999")), "unknown application")
  testthat::expect_error(check(transform(review, message_id = "missing")), "missing from email")
})

testthat::test_that("the Pune social justice letter stays separate from Delhi's postal reply", {
  events <- read.csv(file.path(root, "data", "derived", "events.csv"), colClasses = "character")
  letter <- events[events$msg_id == "1a21d124abed45ed", ]
  testthat::expect_equal(letter$app_id, "MH-036")
  testthat::expect_equal(letter$method, "audit_fix")
})
