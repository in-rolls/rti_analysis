testthat::test_that("attachment OCR reads page four and never reuses text from different bytes", {
  for (command in c("pdftotext", "pdftoppm", "tesseract")) {
    testthat::skip_if_not(nzchar(Sys.which(command)), paste("Missing", command))
  }

  cache_dir <- tempfile("attachment cache ")
  dir.create(cache_dir)
  path <- file.path(cache_dir, "letter.pdf")
  writeLines("old three-page cache", file.path(cache_dir, "letter.txt"))

  write_letter <- function(word, header = "") {
    grDevices::pdf(path, width = 7, height = 3)
    graphics::par(mar = rep(0, 4))
    graphics::plot.new()
    graphics::text(0.5, 0.5, header, cex = 0.5)
    for (page in 2:4) graphics::plot.new()
    graphics::text(0.5, 0.5, word, family = "HersheySans", cex = 2)
    grDevices::dev.off()
  }

  write_letter("APPLICATION")
  text <- read_attachment_text(path, cache_dir)
  testthat::expect_match(text, "APPLICATION")
  testthat::expect_identical(read_attachment_text(path, cache_dir), text)

  write_letter("PAYMENT", strrep("Searchable cover letter ", 4))
  testthat::expect_match(read_attachment_text(path, cache_dir), "PAYMENT")
  unlink(cache_dir, recursive = TRUE)
})
