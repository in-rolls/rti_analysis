test_that("office caseload rows are valid, traceable and consistent with their entries", {
  cl <- readr::read_csv(here::here("data", "hand", "office_caseload.csv"), col_types = readr::cols(.default = "c"))
  ent <- readr::read_csv(here::here("data", "hand", "register_entries.csv"), col_types = readr::cols(.default = "c"))
  items <- readr::read_csv(here::here("data", "hand", "reply_items.csv"), col_types = readr::cols(.default = "c"))
  links <- readr::read_csv(here::here("data", "hand", "source_links.csv"), col_types = readr::cols(.default = "c"))
  measures <- c("received", "disposed_total", "disposed_30", "rejected", "transferred", "pending")
  how <- c("stated", "summed", "counted", "zero_stated", "not_given")

  expect_false(anyDuplicated(cl$reply_id) > 0)
  registers <- items$reply_id[items$element == "register" & items$form %in% c("A", "B", "C")]
  expect_setequal(cl$reply_id, registers)
  for (m in measures) {
    expect_true(all(cl[[paste0(m, "_how")]] %in% how), info = m)
    given <- cl[[paste0(m, "_how")]] != "not_given"
    expect_true(all(grepl("^\\d+$", cl[[m]][given])), info = m)
    expect_true(all(is.na(cl[[m]][!given])), info = m)
  }
  dated <- !is.na(cl$period_start) & !is.na(cl$period_end)
  expect_true(all(as.Date(cl$period_end[dated]) >= as.Date(cl$period_start[dated])))
  expect_true(all(cl$adds_up %in% c("yes", "no", "na")))
  expect_true(all(cl$entries %in% c("complete", "partial", "none")))
  expect_true(all(cl$second_pass %in% c("yes", "no")))

  first_md5 <- sub(";.*", "", cl$source_md5)
  expect_true(all(paste(cl$reply_id, first_md5) %in% paste(links$reply_id, links$md5)))
  expect_true(all(ent$reply_id %in% cl$reply_id))
  outcomes <- c("supplied", "rejected", "transferred", "pending", "disposed", "fee_demanded", "unknown")
  expect_true(all(ent$outcome %in% outcomes))
  expect_true(all(ent$in_period %in% c("yes", "no", "unknown")))

  complete <- cl[cl$entries == "complete", ]
  in_period <- table(ent$reply_id[ent$in_period == "yes"])
  expect_equal(as.integer(complete$received), as.integer(in_period[complete$reply_id]))
})
