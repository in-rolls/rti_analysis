test_that("linked documents are pinned and tied to a reply letter", {
  linked <- readr::read_csv(here::here("data", "hand", "linked_documents.csv"), col_types = readr::cols(.default = "c"))
  links <- readr::read_csv(here::here("data", "hand", "source_links.csv"), col_types = readr::cols(.default = "c"))
  expect_true(all(linked$status %in% c("fetched", "not_fetched", "index")))
  expect_true(all(grepl("^https://", linked$url)))
  expect_false(anyDuplicated(linked$file) > 0)
  fetched <- linked[linked$status == "fetched", ]
  expect_true(all(grepl("^[0-9a-f]{32}$", fetched$md5)))
  expect_true(all(paste(linked$reply_id, linked$letter_md5) %in% paste(links$reply_id, links$md5)))
  expect_false(any(grepl("^rti responses", linked$file)))
  expect_false(any(grepl("(^/|\\.\\.)", linked$file)))
})
