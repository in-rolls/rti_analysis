testthat::test_that("status pages must identify an issued application", {
  documents <- data.frame(path = c("Status_TG-93.png", "Status_unknown.png"))
  issued_ids <- "TG-093"
  testthat::expect_error(match_documents(documents, "RTI Status", issued_ids), "1 of 2")
  documents$path[2] <- "Status_TG-999.png"
  testthat::expect_error(match_documents(documents, "RTI Status", issued_ids), "1 of 2")
  testthat::expect_warning(
    receipts <- match_documents(documents, "Filed_RTI", issued_ids),
    "1 of 2"
  )
  testthat::expect_identical(receipts$app_id, issued_ids)
})
