source("R/config.R")

parse_emails <- function(raw_root) {
  manifest <- readr::read_csv(here::here("data", "raw_manifest.csv"), show_col_types = FALSE)
  batches <- find_pinned_originals(raw_root, "email_tracker/raw", manifest)

  # Verify and read ----
  actual <- unname(tools::md5sum(file.path(raw_root, batches$path)))
  if (!identical(actual, batches$md5)) stop("Raw email batches do not match data/raw_manifest.csv")

  ## A message re-collected after a crash appears twice; the later batch wins
  records <- list()
  n_lines <- 0L
  for (f in sort(batches$path)) {
    for (line in readLines(file.path(raw_root, f), warn = FALSE, encoding = "UTF-8")) {
      if (!nzchar(stringr::str_trim(line))) next
      r <- jsonlite::fromJSON(line, simplifyVector = FALSE)
      records[[r$id]] <- r
      n_lines <- n_lines + 1L
    }
  }

  # Classify ----
  to_ist <- function(x) {
    if (is.null(x) || !nzchar(x)) {
      return(as.POSIXct(NA, tz = "Asia/Kolkata"))
    }
    lubridate::with_tz(lubridate::ymd_hms(x, tz = "UTC", quiet = TRUE), "Asia/Kolkata")
  }

  parsed <- purrr::map(records, function(r) {
    x <- classify_email(r)
    saved <- Filter(function(a) !is.null(a$drive_id), r$attachments)
    list(
      msg_id = r$id, account = dplyr::coalesce(r$account, ""), at = to_ist(r$date_iso),
      kind = x$kind, portal_state = x$state, fields = x$fields, attachments = saved,
      sender = extract_email_sender(r$from),
      sender_name = stringr::str_trim(stringr::str_remove(dplyr::coalesce(r$from, ""), "\\s*<[^>]*>"), side = "both"),
      subject = stringr::str_sub(clean_text(r$subject), 1, 200)
    )
  })

  emails <- dplyr::tibble(
    msg_id = purrr::map_chr(parsed, "msg_id"),
    account = purrr::map_chr(parsed, "account"),
    at = as.POSIXct(purrr::map_dbl(parsed, \(x) as.numeric(x$at)),
      origin = "1970-01-01",
      tz = "Asia/Kolkata"
    ),
    kind = purrr::map_chr(parsed, "kind"),
    portal_state = purrr::map_chr(parsed, "portal_state"),
    sender = purrr::map_chr(parsed, "sender"),
    sender_name = purrr::map_chr(parsed, "sender_name"),
    subject = purrr::map_chr(parsed, "subject"),
    fields = purrr::map(parsed, "fields"),
    attachments = purrr::map(parsed, "attachments")
  ) |>
    dplyr::mutate(date = as.Date(at, tz = "Asia/Kolkata")) |>
    dplyr::arrange(at, msg_id)

  ## Keep messages up to the end of the data date; undated stubs cannot be placed, so they stay out
  n_all <- nrow(emails)
  n_undated <- sum(is.na(emails$date))
  emails <- emails |> dplyr::filter(!is.na(date), date <= as_of)


  dir.create(here::here("data", "derived"), recursive = TRUE, showWarnings = FALSE)
  email_audit <- dplyr::tibble(
    measure = c(
      "lines in batch files", "unique messages", "undated stubs left out",
      "after the data date, left out", "kept"
    ),
    n = c(n_lines, n_all, n_undated, n_all - n_undated - nrow(emails), nrow(emails))
  )
  readr::write_csv(email_audit, here::here("data", "derived", "email_audit.csv"))
  print(email_audit)
  print(dplyr::count(emails, kind, sort = TRUE))
  emails
}

read_sheets <- function(raw_root) {
  freeze_dir <- file.path(raw_root, raw_freeze)
  rules <- readr::read_csv(file.path(freeze_dir, "ra_sheet_rules.csv"), show_col_types = FALSE)
  assignments <- read_assignments()

  group_ras <- list(RA1_RA3 = c("RA1", "RA3"), RA2_RA4 = c("RA2", "RA4"))

  ## A filed row whose id cell was overwritten with a note: its office name still identifies it
  recover_id <- function(office, group) {
    hit <- assignments |>
      dplyr::filter(
        stringr::str_to_lower(stringr::str_trim(office_name)) == stringr::str_to_lower(stringr::str_trim(office)),
        assigned_ra %in% group_ras[[group]]
      )
    if (nrow(hit) == 1) hit$app_id else ""
  }

  read_tab <- function(rule) {
    path <- file.path(freeze_dir, "ra_sheets", rule$file)
    grid <- read.csv(path,
      header = FALSE, colClasses = "character", check.names = FALSE,
      encoding = "UTF-8", fileEncoding = "UTF-8-BOM", na.strings = character()
    )
    if (nrow(grid) < 2) {
      return(NULL)
    }
    header <- stringr::str_to_lower(stringr::str_trim(unlist(grid[1, ])))
    ## A header can repeat across a tab: take the first non-blank value, as the tracker does
    pick <- function(row, ...) {
      for (key in c(...)) {
        values <- stringr::str_trim(row[header == key])
        values <- values[nzchar(values)]
        if (length(values) > 0) {
          return(values[1])
        }
      }
      ""
    }
    purrr::map_dfr(seq(2, nrow(grid)), function(i) {
      row <- unlist(grid[i, ])
      id_cell <- stringr::str_to_upper(pick(row, "application_id"))
      reg_raw <- pick(row, "registration_number")
      recovered <- FALSE
      if (!stringr::str_detect(id_cell, app_re)) {
        if (!nzchar(id_cell) || !is_real_reg(reg_raw)) {
          return(NULL)
        }
        id_cell <- recover_id(pick(row, "office_name"), rule$group)
        recovered <- TRUE
        if (!nzchar(id_cell)) {
          return(NULL)
        }
      }
      filing <- parse_sheet_date(pick(row, "filing_date"))
      contact <- paste(
        pick(row, "pio_name"), pick(row, "contact details of nodal officer"),
        pick(row, "email-id"), pick(row, "notes")
      )
      emails <- unique(vapply(stringr::str_extract_all(contact, email_re)[[1]], fix_email, ""))
      dplyr::tibble(
        app_id = id_cell, group = rule$group, person = rule$person, tab = rule$tab,
        reg_raw = reg_raw, reg_no = normalize_registration(reg_raw),
        sheet_filing_date = filing$day, sheet_filing_at = filing$at,
        sheet_response_date = parse_sheet_date(pick(row, "response_date"))$day,
        outcome = pick(row, "filing_outcome"), not_filed_reason = pick(row, "not_filed_reason"),
        notes = pick(row, "notes"), pio_emails = list(unname(emails[nzchar(emails)])),
        id_recovered = recovered
      )
    })
  }

  counted <- rules |> dplyr::filter(use == "count")
  if (any(rules$use == "unrecognised")) {
    print(dplyr::filter(rules, use == "unrecognised") |> dplyr::select(group, tab))
    stop("RA sheet tabs not covered by the rules")
  }

  rows <- purrr::map_dfr(seq_len(nrow(counted)), \(i) read_tab(counted[i, ]))

  # One row per application ----
  ## The first row carrying a registration number wins; the rest are flagged
  register <- rows |>
    dplyr::mutate(has_reg = nzchar(reg_no), real_reg = is_real_reg(reg_no)) |>
    dplyr::arrange(app_id, dplyr::desc(has_reg)) |>
    dplyr::group_by(app_id) |>
    dplyr::mutate(
      n_tabs = dplyr::n(),
      conflicting_regs = dplyr::n_distinct(reg_no[has_reg]) > 1
    ) |>
    dplyr::slice(1) |>
    dplyr::ungroup()


  ra_filings <- register |>
    dplyr::transmute(app_id, group,
      reg_cell = dplyr::case_when(real_reg ~ "number", has_reg ~ "text", TRUE ~ "empty"),
      sheet_filing_date, sheet_response_date, n_tabs, conflicting_regs, id_recovered
    )
  readr::write_csv(ra_filings, here::here("data", "derived", "ra_filings.csv"), na = "")

  print(dplyr::count(ra_filings, stringr::str_sub(app_id, 1, 2), reg_cell))
  cat(
    "Recovered ids:", sum(ra_filings$id_recovered), "; conflicting numbers:",
    sum(ra_filings$conflicting_regs), "\n"
  )
  register
}

read_status_pages <- function(raw_root) {
  manifest <- readr::read_csv(here::here("data", "raw_manifest.csv"), show_col_types = FALSE)

  ## The text layer when there is one, otherwise OCR. Sparse-text mode (--psm 11) reads the status
  ## badges as well as the stamps.
  page_text <- function(path) {
    ocr <- function(png) {
      args <- c(shQuote(png), "stdout", "--dpi", "300", "--psm", "11")
      paste(system2("tesseract", args, stdout = TRUE, stderr = FALSE), collapse = "\n")
    }
    if (stringr::str_detect(path, stringr::regex("\\.pdf$", ignore_case = TRUE))) {
      text <- system2("pdftotext", c("-layout", shQuote(path), "-"), stdout = TRUE, stderr = FALSE)
      text <- paste(text, collapse = "\n")
      if (nchar(stringr::str_remove_all(text, "\\s")) >= 100) {
        return(text)
      }
      prefix <- tempfile("page")
      system2("pdftoppm", c("-r", "200", "-png", "-singlefile", shQuote(path), shQuote(prefix)))
      return(ocr(paste0(prefix, ".png")))
    }
    ocr(path)
  }

  pages <- find_pinned_originals(raw_root, "RTI Status", manifest) |>
    dplyr::mutate(app_id = id_from_name(path), page = portable_name(basename(path))) |>
    dplyr::filter(!is.na(app_id))

  read <- purrr::map(file.path(raw_root, pages$path), \(path) parse_status_page(page_text(path)))
  status_pages <- pages |>
    dplyr::transmute(app_id, page) |>
    dplyr::mutate(
      status = purrr::map_chr(read, "status"),
      action_date = do.call(c, purrr::map(read, "action_date")),
      remark = purrr::map_chr(read, "remark"),
      read_by = purrr::map_chr(read, "read_by")
    )

  ## Pages the reader cannot classify are read by eye and recorded in data/hand/status_page_reads.csv
  by_eye <- readr::read_csv(here::here("data", "hand", "status_page_reads.csv"),
    col_types = readr::cols(action_date = "D", .default = "c"), show_col_types = FALSE
  )
  status_pages <- status_pages |>
    dplyr::rows_update(
      by_eye |> dplyr::transmute(page, status, action_date, read_by = "by eye"),
      by = "page", unmatched = "error"
    ) |>
    dplyr::arrange(app_id, page)

  unread <- status_pages |> dplyr::filter(status == "unread")
  if (nrow(unread) > 0) stop("Status pages to read by eye: ", paste(unread$page, collapse = ", "))
  readr::write_csv(status_pages, here::here("data", "derived", "status_pages.csv"), na = "")
  print(dplyr::count(status_pages, status, read_by))
}

raw_root <- raw_directory()
emails <- parse_emails(raw_root)
register <- read_sheets(raw_root)
read_status_pages(raw_root)
source("scripts/02_match_events.R")
match_events(raw_root, emails, register)
build_status(raw_root, register)
write_build_stamp(here::here(), raw_freeze, as_of)
message("Wrote ", stamp_path)
