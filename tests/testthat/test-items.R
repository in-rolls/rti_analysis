## A toy application with one reply, built in full, so each check can be broken on purpose
toy_items <- function() {
  requests <- tidyr::expand_grid(letter_version = "v3", element = item_elements) |>
    dplyr::mutate(asked = "asked", wording = NA_character_)
  replies <- dplyr::tibble(reply_id = "XX-001-R1", app_id = "XX-001", office_role = "original", coded_by = "test")
  items <- dplyr::tibble(
    app_id = "XX-001", reply_id = "XX-001-R1", element = item_elements, status = "supplied",
    form = dplyr::if_else(item_elements == "register", "C", NA_character_), coverage = NA_character_,
    usable = dplyr::if_else(item_elements %in% usable_elements, "stated", NA_character_),
    value = dplyr::if_else(item_elements %in% usable_elements, "1", NA_character_),
    return_year = dplyr::if_else(item_elements == "sec25", "2025-26", NA_character_),
    source_md5 = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", page = "1", coded_by = "test",
    checked_by = NA_character_
  )
  links <- dplyr::tibble(
    md5 = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", path_md5 = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
    app_id = "XX-001", reply_id = "XX-001-R1", role = "letter"
  )
  list(requests = requests, replies = replies, links = links, items = items)
}
toy_apps <- dplyr::tibble(app_id = "XX-001", filed = 1L, template_version = "v3")
toy_manifest <- dplyr::tibble(md5 = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", path_md5 = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb")

testthat::test_that("the toy item tables pass every check", {
  testthat::expect_identical(validate_items(toy_items(), toy_apps, toy_manifest), character())
})

testthat::test_that("each item check fails when its input is broken", {
  expect_problem <- function(tabs, pattern, apps = toy_apps, manifest = toy_manifest) {
    testthat::expect_true(any(grepl(pattern, validate_items(tabs, apps, manifest))))
  }
  t <- toy_items()
  t$items$status[2] <- "given"
  expect_problem(t, "unknown status")
  t <- toy_items()
  t$items <- t$items[-3, ]
  expect_problem(t, "missing an element row")
  t <- toy_items()
  t$items <- dplyr::bind_rows(t$items, t$items[1, ])
  expect_problem(t, "element twice")
  t <- toy_items()
  t$items$page[4] <- NA
  expect_problem(t, "cites no source and page")
  ## Silent rows cite the reply they are silent in (Gaurav, 22 Dec)
  t <- toy_items()
  t$items$status[4] <- "silent"
  t$items$source_md5[4] <- NA
  expect_problem(t, "cites no source and page")
  ## Stated means a printed number: a phrase alone is not stated (Gaurav, 22 Dec)
  t <- toy_items()
  t$items$value[t$items$element == "disposed_30"] <- NA
  expect_problem(t, "stated measure with no number")
  t$items$usable[t$items$element == "disposed_30"] <- "no"
  testthat::expect_false(any(grepl("stated measure", validate_items(t, toy_apps, toy_manifest))))
  t <- toy_items()
  t$items$page[4] <- "1; touch x"
  expect_problem(t, "not a single page number")
  t <- toy_items()
  t$items$source_md5[4] <- "cccccccccccccccccccccccccccccccc"
  expect_problem(t, "not linked to its reply")
  other_file <- dplyr::tibble(md5 = "dddddddddddddddddddddddddddddddd", path_md5 = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb")
  expect_problem(toy_items(), "not pinned in the manifest", manifest = other_file)
  ## A file inside a pinned archive is pinned through the archive, under the archive's key
  zip_pin <- dplyr::tibble(md5 = "eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee", path_md5 = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb")
  t <- toy_items()
  t$members <- dplyr::tibble(
    archive_md5 = zip_pin$md5, member = "x/a.pdf", md5 = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", bytes = "1"
  )
  testthat::expect_identical(validate_items(t, toy_apps, zip_pin), character())
  t$members$archive_md5 <- "ffffffffffffffffffffffffffffffff"
  expect_problem(t, "archive not pinned", manifest = zip_pin)
  expect_problem(t, "not pinned in the manifest", manifest = zip_pin)
  t <- toy_items()
  t$requests$asked[t$requests$element == "by_month"] <- "not_asked"
  expect_problem(t, "did not ask for is coded")
  t <- toy_items()
  t$items$status[t$items$element == "sec25"] <- "not_asked"
  expect_problem(t, "not_asked on an element")
  t <- toy_items()
  t$items$usable[t$items$element == "register"] <- "stated"
  expect_problem(t, "not a measure")
  t <- toy_items()
  t$items$coded_by[1] <- NA
  expect_problem(t, "no coder")
  expect_problem(toy_items(), "not filed", apps = dplyr::mutate(toy_apps, filed = 0L))
})

testthat::test_that("full needs both core measures and the return; totals without the 30-day count are partial", {
  t <- toy_items()
  testthat::expect_identical(summarize_items(t)$disposition_items, "full")
  t$items$status[t$items$element == "disposed_30"] <- "silent"
  testthat::expect_identical(summarize_items(t)$disposition_items, "partial")
  t <- toy_items()
  t$items$status[t$items$element == "sec25"] <- "not_held"
  t$items$return_year <- NA
  testthat::expect_identical(summarize_items(t)$disposition_items, "full")
  t$items$status[t$items$element == "sec25"] <- "silent"
  testthat::expect_identical(summarize_items(t)$disposition_items, "partial")
  t <- toy_items()
  t$items$return_year[t$items$element == "sec25"] <- NA
  testthat::expect_identical(summarize_items(t)$disposition_items, "partial")
  t <- toy_items()
  t$items$status <- "refused"
  t$items$return_year <- NA
  testthat::expect_identical(summarize_items(t)$disposition_items, "none_sent")
})

testthat::test_that("strict full is never more lenient than full", {
  t <- toy_items()
  t$items$usable[t$items$element == "disposed_30"] <- "no"
  out <- summarize_items(t)
  testthat::expect_identical(out$disposition_items, "partial")
  testthat::expect_identical(out$disposition_strict, "partial")
})

testthat::test_that("a second reply can supply what the first left out", {
  t <- toy_items()
  second <- dplyr::mutate(t$items, reply_id = "XX-001-R2", status = "silent")
  second$status[second$element == "disposed_30"] <- "supplied"
  t$items$status[t$items$element == "disposed_30"] <- "silent"
  t$items <- dplyr::bind_rows(t$items, second)
  out <- summarize_items(t)
  testthat::expect_identical(out$n_replies, 2L)
  testthat::expect_identical(out$disposition_items, "full")
})

testthat::test_that("joining the item summary keeps one row per application", {
  s <- summarize_items(toy_items())
  stage <- run_stage("10_summarize_items.R", rti = read_analysis())
  testthat::expect_identical(nrow(stage$join_items(toy_apps, s)), 1L)
  testthat::expect_error(stage$join_items(toy_apps, dplyr::bind_rows(s, s)), "twice")
})

testthat::test_that("archive members match the pinned archives when the originals are here", {
  members <- read_hand("archive_members.csv", root)
  testthat::expect_false(any(duplicated(paste(members$archive_md5, members$member))))
  raw_root <- path.expand(Sys.getenv("RTI_RAW"))
  testthat::skip_if(!nzchar(raw_root) || !dir.exists(raw_root), "originals are not on this machine")
  manifest <- read.csv(file.path(root, "data", "raw_manifest.csv"), colClasses = "character")
  archives <- find_pinned_originals(raw_root, "email_tracker/attachments", manifest) |>
    dplyr::filter(md5 %in% members$archive_md5)
  testthat::expect_setequal(archives$md5, unique(members$archive_md5))
  for (i in seq_len(nrow(archives))) {
    inside <- utils::unzip(file.path(raw_root, archives$path[i]), list = TRUE)
    inside <- inside[inside$Length > 0, ]
    mine <- members[members$archive_md5 == archives$md5[i], ]
    testthat::expect_setequal(inside$Name, mine$member)
    tmp <- withr::local_tempdir()
    utils::unzip(file.path(raw_root, archives$path[i]), exdir = tmp)
    testthat::expect_equal(unname(tools::md5sum(file.path(tmp, mine$member))), mine$md5)
  }
})

testthat::test_that("the committed item tables are consistent with the analysis and the manifest", {
  tabs <- read_item_tables(root)
  manifest <- readr::read_csv(file.path(root, "data", "raw_manifest.csv"), col_types = "cccc")
  testthat::expect_identical(validate_items(tabs, read_analysis(), manifest), character())
})

testthat::test_that("requests.csv quotes each letter version word for word", {
  pins <- read.csv(file.path(root, "data", "letters.csv"), colClasses = "character")
  testthat::expect_true(all(grepl("^[0-9a-f]{40}$", pins$ref) & grepl("^[0-9a-f]{32}$", pins$md5)))
  requests <- read_hand("requests.csv", root)
  filed <- read_analysis() |> dplyr::filter(filed == 1L)
  testthat::expect_setequal(unique(requests$letter_version), unique(filed$template_version))
  testthat::expect_identical(nrow(check_request_wording(requests, root)), 0L)
  broken <- requests
  broken$wording[2] <- paste(broken$wording[2], "and a phrase the letter never used")
  testthat::expect_identical(nrow(check_request_wording(broken, root)), 1L)
})
