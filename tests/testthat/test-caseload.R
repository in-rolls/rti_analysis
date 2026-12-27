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

  ## Counted 30-day figures follow one rule: both dates recorded, 0 to 30 days apart, any outcome
  days <- as.integer(as.Date(ent$disposed_on) - as.Date(ent$received_on))
  within_30 <- ent$in_period == "yes" & !is.na(days) & days >= 0 & days <= 30
  counted <- complete[complete$disposed_30_how == "counted", ]
  recount <- vapply(counted$reply_id, \(id) sum(within_30[ent$reply_id == id]), integer(1))
  expect_gt(nrow(counted), 30)
  expect_identical(counted$reply_id[as.integer(counted$disposed_30) != recount], character())
})

test_that("the adjudication's two values are the two passes' values", {
  chr <- readr::cols(.default = "c")
  dir <- here::here("data", "hand", "caseload_passes")
  adj <- readr::read_csv(here::here("data", "hand", "caseload_adjudication.csv"), col_types = chr)
  pass_a <- readr::read_csv(file.path(dir, "caseload_pass_a.csv"), col_types = chr)
  pass_b <- readr::read_csv(file.path(dir, "caseload_pass_b.csv"), col_types = chr)
  cl <- readr::read_csv(here::here("data", "hand", "office_caseload.csv"), col_types = chr)
  expect_false(anyDuplicated(pass_a$reply_id) > 0)
  expect_false(anyDuplicated(pass_b$reply_id) > 0)
  expect_false(anyDuplicated(adj[c("reply_id", "field")]) > 0)
  expect_setequal(pass_a$reply_id, cl$reply_id)
  expect_setequal(pass_b$reply_id, cl$reply_id[cl$second_pass == "yes"])

  fields <- c(
    "received", "disposed_total", "disposed_30", "rejected", "transferred", "pending",
    "period_start", "period_end", "in_period_only"
  )
  expect_true(all(adj$field %in% fields))
  ids <- pass_b$reply_id
  for (field in fields) {
    a <- pass_a[[field]][match(ids, pass_a$reply_id)]
    b <- pass_b[[field]]
    different <- dplyr::coalesce(a, "") != dplyr::coalesce(b, "")
    rows <- adj[adj$field == field, ]
    expect_setequal(rows$reply_id, ids[different])
    i <- match(rows$reply_id, ids)
    expect_identical(rows$value_a, a[i])
    expect_identical(rows$value_b, b[i])
    expect_identical(rows$final, cl[[field]][match(rows$reply_id, cl$reply_id)])
  }
})
