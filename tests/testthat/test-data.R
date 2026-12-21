applications <- read_analysis()

testthat::test_that("the manifest pins every original, and matches them when they are available", {
  manifest <- read.csv(file.path(root, "data", "raw_manifest.csv"), colClasses = "character")
  testthat::expect_false(anyNA(manifest$md5))
  testthat::expect_false(any(duplicated(manifest$path_md5)))
  folders <- c("email_tracker/raw", "email_tracker/attachments", "rti responses", "Filed_RTI", "RTI Status")
  testthat::expect_true(all(folders %in% manifest$folder))
  ## 2,148 at the 2 December freeze, plus DL-035's Action History page (docs/data.md)
  testthat::expect_equal(nrow(manifest), 2149L)
  raw_root <- path.expand(Sys.getenv("RTI_RAW"))
  testthat::skip_if(!nzchar(raw_root) || !dir.exists(raw_root), "originals are not on this machine")
  source(file.path(root, "R", "raw.R"), local = TRUE)
  batches <- find_pinned_originals(raw_root, "email_tracker/raw", manifest)
  testthat::expect_equal(unname(tools::md5sum(file.path(raw_root, batches$path))), batches$md5)
})

testthat::test_that("sample accounting holds by state", {
  testthat::expect_equal(nrow(applications), 1665L)
  testthat::expect_false(any(duplicated(applications$app_id)))
  testthat::expect_equal(sum(applications$filed), 990L)
  testthat::expect_equal(sum(!is.na(applications$filing_date)), 990L)
  testthat::expect_equal(sum(applications$past30), 990L)
  past30 <- table(applications$state[applications$past30 == 1])
  testthat::expect_equal(
    as.integer(past30[c("TN", "TG", "KA", "DL", "MH")]), c(525L, 211L, 149L, 44L, 61L)
  )
})

testthat::test_that("a note in the number cell does not make an application filed", {
  failed <- c("TN-509", "TN-513", "TN-592")
  testthat::expect_true(all(applications$filed[applications$app_id %in% failed] == 0L))
  testthat::expect_true(all(is.na(applications$filing_date[applications$app_id %in% failed])))
  ## A note in the cell plus a portal acknowledgment is still a filing
  testthat::expect_equal(applications$filed[applications$app_id == "TN-223"], 1L)
  ## So is a portal decision: KA-150's sheet says no number was issued, but the portal rejected it
  testthat::expect_equal(applications$filed[applications$app_id == "KA-150"], 1L)
})

testthat::test_that("past day 30 means exactly 30 or more days of exposure", {
  testthat::expect_true(all(applications$exposure[applications$past30 == 1] >= 30))
  immature_exposure <- applications$exposure[applications$past30 == 0]
  testthat::expect_true(all(is.na(immature_exposure) | immature_exposure < 30))
  testthat::expect_true(all(is.na(applications$any_30[applications$past30 == 0])))
  testthat::expect_false(any(is.na(applications$any_30[applications$past30 == 1])))
})

testthat::test_that("outcomes are nested and dated in order", {
  testthat::expect_true(all(is.na(applications$days_any) | applications$days_any >= 0))
  testthat::expect_true(all(is.na(applications$date_any) | applications$date_any <= as_of))
  testthat::expect_true(all(applications$filed[!is.na(applications$date_any)] == 1L))
  e <- applications[applications$past30 == 1, ]
  testthat::expect_true(all(e$reply_30 <= e$any_30))
  testthat::expect_true(all(e$info_30 <= e$reply_30))
  testthat::expect_true(all(e$any_strict_30 <= e$any_30))
  testthat::expect_identical(is.na(applications$any_strict_30), is.na(applications$any_30))
})

testthat::test_that("excluding weak email links retains other actions through day 30", {
  # TN-926 was transferred on day 2. KA-077 was returned on day 30.
  backed <- c("TN-926", "KA-077", "TG-232", "KA-024", "KA-041", "MH-005")
  testthat::expect_equal(applications$any_strict_30[match(backed, applications$app_id)], rep(100, length(backed)))
  # TN-961 has only a low-confidence email match.
  lost <- which(applications$any_30 == 100 & applications$any_strict_30 == 0)
  testthat::expect_equal(applications$app_id[lost], "TN-961")
})

testthat::test_that("transfers are not replies, and replies after a transfer count", {
  ## KA-061: the portal's "returned" notice was the closure of a s.6(3) transfer (event_kinds.csv)
  testthat::expect_true(is.na(applications$days_reply[applications$app_id == "KA-061"]))
  ## MH-005: the 24 Oct email is the transfer letter; the transferee replied with information on day 46
  mh005 <- applications[applications$app_id == "MH-005", ]
  testthat::expect_equal(mh005$days_reply, 46L)
  testthat::expect_equal(mh005$days_info, 46L)
  testthat::expect_equal(mh005$any_30, 100)
  ## A transfer letter never dates a reply
  moved <- applications[applications$doc_is_transfer, ]
  other_events <- moved$date_reply %in% c(moved$date_notice, moved$date_fee, moved$date_later_reply)
  testthat::expect_true(all(is.na(moved$date_reply) | moved$date_reply != moved$date_doc | other_events))
})

testthat::test_that("status pages decide office action and unpaid fees", {
  pages <- read.csv(file.path(root, "data", "derived", "status_pages.csv"), colClasses = "character")
  testthat::expect_false(any(pages$status == "unread"))
  unpaid <- pages$app_id[pages$status == "fee_unpaid"]
  testthat::expect_equal(length(unpaid), 7L)
  testthat::expect_true(all(applications$filed[applications$app_id %in% unpaid] == 0L))
  ## DL-021 was disposed of on day 26, shown only on its status page
  testthat::expect_equal(applications$days_reply[applications$app_id == "DL-021"], 26L)
})

testthat::test_that("arms follow the design: 30% legal within each randomization block", {
  tn <- applications[applications$state == "TN", ]
  testthat::expect_equal(sum(tn$legal), 300L)
  by_stratum <- tapply(tn$legal, tn$block, function(x) abs(sum(x) - 0.3 * length(x)))
  testthat::expect_true(all(by_stratum <= 1))
  other <- applications[applications$state != "TN", ]
  by_block <- tapply(other$legal, other$block, function(x) abs(sum(x) - 0.3 * length(x)))
  testthat::expect_true(all(by_block <= 1))
  testthat::expect_equal(sort(unique(other$block[other$state == "DL"])), c(
    "DL dm2026q3_01", "DL dm2026q3_02"
  ))
})

testthat::test_that("phone calls appear only where they could be received", {
  calls <- applications[applications$phone_call == 1L, ]
  testthat::expect_equal(nrow(calls), 10L)
  testthat::expect_true(all(calls$assigned_ra %in% c("RA2", "RA4")))
  testthat::expect_true(all(calls$filed == 1L))
  ## TN-719's call came on 30 October, after the first data date but before this one
  testthat::expect_true("TN-719" %in% calls$app_id)
})

testthat::test_that("hand corrections and adjudicated coding are applied", {
  testthat::expect_true(is.na(applications$disposition[applications$app_id == "TG-150"]))
  testthat::expect_equal(applications$disposition[applications$app_id == "TG-162"], "full")
  ## MH-002's portal reply, once known only from an RA note, was recovered from WhatsApp
  testthat::expect_equal(applications$disposition[applications$app_id == "MH-002"], "returned")
  testthat::expect_equal(applications$treatment[applications$app_id == "TN-027"], "plain")
  ## A portal status page is not a reply
  testthat::expect_true(is.na(applications$disposition[applications$app_id == "TN-469"]))
  ## Coded only in the second round
  testthat::expect_equal(applications$disposition[applications$app_id == "TN-492"], "partial")
  ## Letter dated 13 October, not the portal's 22 October
  testthat::expect_equal(applications$coded_response_date[applications$app_id == "KA-137"], as.Date("2026-10-13"))
  ## No dated letter, but still a reply with a date
  testthat::expect_equal(applications$coded_response_date[applications$app_id == "MH-022"], as.Date("2026-10-23"))
  testthat::expect_equal(sum(applications$coded), 215L)
  ## Full requires the Section 25 return to be answered as well
  testthat::expect_equal(sum(applications$disposition == "full", na.rm = TRUE), 38L)
})

testthat::test_that("every coded reply obeys the written coding rules", {
  coded <- applications[applications$coded == 1L, ]
  has_data <- coded$granularity %in% c("format_a", "format_b", "format_c")
  supplied <- coded$q3_sec25 == "supplied"
  full <- coded$disposition == "full"
  testthat::expect_true(all(has_data[full] & coded$q3_sec25[full] %in% c("supplied", "not_held")))
  partial <- coded$disposition == "partial"
  testthat::expect_true(all((has_data | supplied | coded$granularity == "narrative_only")[partial]))
  none <- coded$disposition %in% c("fee_pending", "denied", "returned", "transferred")
  testthat::expect_false(any((has_data | supplied)[none]))
})

testthat::test_that("every coded reply has its document in the archive", {
  ## Except the reply filed under the wrong id, which is counted under TG-150's name.
  ## A portal reply may exist only as a saved status page (DL-024, DL-043).
  coded <- applications[applications$coded == 1L & applications$app_id != "TG-162", ]
  testthat::expect_true(all(coded$n_reply_pdfs > 0 | coded$n_status_pages > 0))
})

testthat::test_that("every upstream file is pinned to a full commit and a checksum", {
  pins <- read.csv(file.path(root, "data", "upstream.csv"), colClasses = "character")
  testthat::expect_equal(nrow(pins), 10L)
  testthat::expect_true(all(grepl("^[0-9a-f]{40}$", pins$ref)))
  testthat::expect_true(all(grepl("^[0-9a-f]{32}$", pins$md5)))
  for (name in pins$name) {
    testthat::expect_true(file.exists(find_upstream_file(name, root)))
  }
})

testthat::test_that("Tamil Nadu tier counts are the frame's", {
  tiers <- read.csv(file.path(root, "data", "derived", "tn_frame_tiers.csv"))
  testthat::expect_equal(tiers$frame_n[tiers$tier == "Department"], 40L)
  testthat::expect_equal(tiers$frame_n[tiers$tier == "Head of Department"], 321L)
  testthat::expect_equal(tiers$frame_n[tiers$tier == "Sub Office"], 17056L)
})

testthat::test_that("derived data carries no personal columns", {
  files <- list.files(file.path(root, "data", "derived"), "\\.csv$", full.names = TRUE)
  personal <- c(
    "reg_no", "reg_raw", "sender", "sender_name", "subject", "notes", "person",
    "account"
  )
  for (f in files) {
    testthat::expect_length(dplyr::intersect(names(read.csv(f, nrows = 1)), personal), 0L)
  }
})

testthat::test_that("refusal reasons are complete and tied to the Act", {
  reasons <- read.csv(file.path(root, "data", "hand", "refusal_reasons.csv"), colClasses = "character")
  statute <- read.csv(file.path(root, "data", "reference", "rti_act_sections.csv"), colClasses = "character")
  testthat::expect_false(any(duplicated(paste(reasons$app_id, reasons$ground_no))))
  testthat::expect_true(all(reasons$kind %in% c("refusal", "clarification", "not_a_refusal")))
  testthat::expect_true(all(reasons$app_id %in% applications$app_id[applications$coded == 1L]))
  refusals <- reasons[reasons$kind == "refusal", ]
  testthat::expect_true(all(nzchar(refusals$reason_codes)))
  testthat::expect_true(all(refusals$appeal_particulars %in% c("yes", "partial", "no")))
  ## Every section cited is in the reference table, at least at the level of its section
  cited <- trimws(unlist(strsplit(refusals$sections_cited, ",")))
  cited <- setdiff(cited, "none")
  known <- vapply(cited, function(s) {
    s %in% statute$section || any(startsWith(statute$section, paste0(s, "(")))
  }, logical(1))
  testthat::expect_true(all(known))
  ## Every row of the Act has a source and a checksum
  testthat::expect_true(all(nzchar(statute$source_url) & nzchar(statute$source_sha256)))
})

testthat::test_that("the Mandya letter counts only for its application and the second MH-005 transfer is retained", {
  ids <- c("KA-026", "MH-064", "KA-044")
  testthat::expect_equal(applications$n_reply_pdfs[match(ids, applications$app_id)], c(1, 7, 4))
  events <- read.csv(file.path(root, "data", "derived", "events.csv"), colClasses = "character")
  second <- events[events$msg_id == "1a176f5e3e0b3a18", ]
  testthat::expect_equal(second$app_id, "MH-005")
  testthat::expect_equal(second$kind, "transferred")
})

testthat::test_that("every refusal ground records whether a section was cited", {
  reasons <- read.csv(
    file.path(root, "data", "hand", "refusal_reasons.csv"),
    colClasses = "character", na.strings = ""
  )
  blank <- reasons$app_id[reasons$kind == "refusal" & is.na(reasons$sections_cited)]
  ## Known gaps as of the 2 December 2026 coding: fill these, then empty this list
  testthat::expect_setequal(blank, c("DL-002", "KA-021", "TN-636"))
})

testthat::test_that("every application coded as denied has an extracted ground", {
  reasons <- read.csv(file.path(root, "data", "hand", "refusal_reasons.csv"), colClasses = "character")
  denied <- applications$app_id[applications$coded == 1 & applications$disposition %in% "denied"]
  grounds <- reasons$app_id[reasons$kind == "refusal"]
  ## Known gaps as of the 2 December 2026 coding: DL-021 has no row, and DL-020 and KA-006 have only
  ## a not_a_refusal row. Extract or reconcile these, then empty this list
  testthat::expect_setequal(setdiff(denied, grounds), c("KA-006", "DL-020", "DL-021"))
})
