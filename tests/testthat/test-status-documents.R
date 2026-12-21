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

testthat::test_that("OCR reaches page two with or without a searchable header", {
  for (command in c("pdftotext", "pdftoppm", "tesseract")) {
    testthat::skip_if_not(nzchar(Sys.which(command)), paste("Missing", command))
  }

  check_pdf <- function(header) {
    path <- tempfile("status sample ", fileext = ".pdf")
    grDevices::pdf(path, width = 9, height = 3)
    graphics::par(mar = rep(0, 4))
    graphics::plot.new()
    graphics::text(0.5, 0.5, header, cex = 0.7)
    graphics::plot.new()
    # Stroke fonts draw the letters as lines, leaving no searchable text on this page.
    graphics::text(0.5, 0.5, "REQUEST DISPOSED OF as on 17/11/2026", family = "HersheySans", cex = 1.6)
    grDevices::dev.off()

    result <- read_status_document(path)
    unlink(path)
    testthat::expect_equal(result$status, "disposed")
    testthat::expect_equal(result$action_date, as.Date("2026-11-17"))
  }

  check_pdf("")
  check_pdf(strrep("Application history ", 7))
})
