source("R/config.R")

freeze_inputs <- function(raw_root) {
  user_dir <- path.expand("~")

  ## The RA sheets as they stood on the data date, and the tab rules the trackers apply to them
  sheets_copy <- path.expand(Sys.getenv("RTI_SHEETS_COPY"))
  if (!nzchar(sheets_copy)) stop("Set RTI_SHEETS_COPY to the sheets for the freeze date.")
  tracker_config <- path.expand(Sys.getenv(
    "RTI_TRACKER_CONFIG", file.path(user_dir, "rti-email-tracker/config.local.json")
  ))

  freeze_dir <- file.path(raw_root, raw_freeze)
  if (dir.exists(freeze_dir)) stop("Freeze already exists: ", freeze_dir)
  dir.create(dirname(freeze_dir), recursive = TRUE, showWarnings = FALSE)
  staging <- tempfile("pending-", tmpdir = dirname(freeze_dir))
  if (!dir.create(file.path(staging, "ra_sheets"), recursive = TRUE)) stop("Cannot stage the freeze.")
  on.exit(unlink(staging, recursive = TRUE))
  copy_input <- function(from, to) {
    if (!file.copy(from, to)) stop("Could not copy ", basename(from))
  }

  # RA sheets, tab rules and matching terms ----
  config <- jsonlite::fromJSON(tracker_config, simplifyVector = FALSE)
  sheet_manifest <- jsonlite::fromJSON(file.path(sheets_copy, "manifest.json"), simplifyVector = FALSE)
  rule_for <- function(person) Filter(function(r) identical(r$person, person), config$ra_sheets)[[1]]

  ## Neutral group names, so file names in the manifest carry no filer names
  sheet_rules <- purrr::imap_dfr(sheet_manifest$people, function(sheet, person) {
    rule <- rule_for(person)
    group <- if (any(stringr::str_detect(unlist(rule$count), stringr::fixed("RA1(")))) "RA1_RA3" else "RA2_RA4"
    purrr::map_dfr(sheet$tabs, function(tab) {
      use <- if (tab$tab %in% unlist(rule$ignore)) {
        "ignore"
      } else if (tab$tab %in% unlist(rule$count)) {
        "count"
      } else {
        "unrecognised"
      }
      out_file <- paste0(group, "__", stringr::str_replace_all(tab$tab, "[^A-Za-z0-9_]+", "_"), ".csv")
      if (use == "count") {
        copy_input(file.path(sheets_copy, tab$file), file.path(staging, "ra_sheets", out_file))
      }
      dplyr::tibble(group = group, person = person, tab = tab$tab, file = out_file, use = use)
    })
  })
  readr::write_csv(sheet_rules, file.path(staging, "ra_sheet_rules.csv"))
  writeLines(unlist(config$stop_terms), file.path(staging, "stop_terms.txt"))
  copy_input(file.path(raw_root, "email_tracker", "overrides.csv"), staging)

  if (!any(sheet_rules$use == "count") || any(sheet_rules$use == "unrecognised")) stop("Check the sheet rules.")
  if (!file.rename(staging, freeze_dir)) stop("Cannot publish freeze.")
  cat("Frozen RA sheets, tab rules and overrides. Now run make manifest.\n")
}

write_manifest <- function(raw_root) {
  manifest <- purrr::map_dfr(
    c(original_folders, raw_freeze),
    function(applications) list_originals(raw_root, applications)
  )

  manifest <- manifest |>
    dplyr::mutate(md5 = unname(tools::md5sum(file.path(raw_root, path)))) |>
    dplyr::arrange(folder, path_md5)

  if (anyNA(manifest$md5)) stop("Some originals could not be read; is Drive synced?")
  readr::write_csv(dplyr::select(manifest, folder, path_md5, bytes, md5), here::here("data", "raw_manifest.csv"))
  cat("Manifest:", nrow(manifest), "files,", round(sum(manifest$bytes) / 1e9, 2), "GB\n")
}

verify_raw <- function(raw_root) {
  manifest <- readr::read_csv(here::here("data", "raw_manifest.csv"), show_col_types = FALSE)
  found <- purrr::map_dfr(unique(manifest$folder), function(applications) list_originals(raw_root, applications)) |>
    dplyr::mutate(actual = unname(tools::md5sum(file.path(raw_root, path))))

  joined <- manifest |> dplyr::left_join(dplyr::select(found, path_md5, actual), by = "path_md5")
  missing_files <- sum(is.na(joined$actual))
  changed <- sum(!is.na(joined$actual) & joined$actual != joined$md5)

  cat("Files in manifest:", nrow(manifest), "\n")
  cat("Missing:", missing_files, "; changed:", changed, "\n")
  if (missing_files > 0 || changed > 0) quit(status = 1)
  cat(
    "All originals match. New files since the freeze are ignored:",
    nrow(found) - sum(found$path_md5 %in% manifest$path_md5), "\n"
  )
}

fetch_linked <- function(raw_root) {
  # Fetch the public documents that office replies link to instead of attaching ----
  ## Addresses and pinned checksums are in data/hand/linked_documents.csv. Files go to
  ## $RTI_RAW/linked_documents/, outside "rti responses", so they are never counted as replies.
  ## A pinned file that is missing is fetched again (https only) and kept only if its checksum matches.


  linked <- readr::read_csv(here::here("data", "hand", "linked_documents.csv"), col_types = readr::cols(.default = "c"))
  problems <- character()
  for (i in seq_len(nrow(linked))) {
    row <- linked[i, ]
    if (!startsWith(row$url, "https://") || grepl("(^/|\\.\\.)", row$file)) stop("Bad url or file in row ", i)
    dest <- file.path(raw_root, "linked_documents", row$file)
    if (!file.exists(dest)) {
      tmp <- tempfile()
      ok <- tryCatch(
        utils::download.file(row$url, tmp, mode = "wb", quiet = TRUE, method = "libcurl") == 0,
        error = function(e) FALSE,
        warning = function(w) FALSE
      )
      if (!ok) {
        if (row$status != "not_fetched") problems <- c(problems, paste("Could not fetch", row$file))
        next
      }
      if (row$status == "fetched" && unname(tools::md5sum(tmp)) != row$md5) {
        problems <- c(problems, paste("Fetched file does not match its pin:", row$file))
        next
      }
      dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
      file.copy(tmp, dest)
    }
    actual <- unname(tools::md5sum(dest))
    if (row$status == "fetched" && actual != row$md5) {
      problems <- c(problems, paste0("Checksum changed: ", row$file, " (pinned ", row$md5, ", now ", actual, ")"))
    }
    if (row$status == "not_fetched") message("Now available, pin it: ", row$file, " md5 ", actual)
  }
  cat("Linked documents:", nrow(linked), "; problems:", length(problems), "\n")
  if (length(problems) > 0) stop(paste(problems, collapse = "\n"))

  # Read the CIC quarterly return forms that offices linked to ----
  ## Text-layer forms are parsed here; scanned forms are read by hand in data/hand/cic_returns_read.csv.
  ## Block I, "Requests" row: opening balance, received by transfer under s.6(3), received in the quarter,
  ## transferred out, rejected, replied. Needs the files from `make fetch-linked`.


  by_hand <- read_hand("cic_returns_read.csv")
  measures <- c("opening", "received_transfer", "received", "transferred", "rejected", "replied")

  read_form <- function(file) {
    text <- paste(pdftools::pdf_text(file.path(raw_root, "linked_documents", file)), collapse = "\n")
    quarter <- stringr::str_match(text, "Quarter : (\\w+) Quarter \\([^)]*\\)\\s*(\\d{4})-(\\d{4})")
    requests <- stringr::str_match(text, "\\n\\s*Requests((?:\\s+\\d+){6})")
    if (any(is.na(quarter)) || is.na(requests[1, 2])) {
      return(NULL)
    }
    values <- as.integer(strsplit(stringr::str_trim(requests[1, 2]), "\\s+")[[1]])
    tibble::tibble(
      file = file, page = "1", fy = paste0(quarter[1, 3], "-", substr(quarter[1, 4], 3, 4)),
      quarter = as.character(match(quarter[1, 2], c("Ist", "2nd", "3rd", "4th"))),
      !!!stats::setNames(as.list(as.character(values)), measures),
      read_by = "scripts/00_prepare_inputs.R", note = "text layer"
    )
  }

  forms <- linked |>
    dplyr::filter(status == "fetched", grepl("quarterly_returns/.*\\.pdf$", file), !file %in% by_hand$file)
  parsed <- purrr::map_dfr(forms$file, read_form) |>
    dplyr::left_join(dplyr::select(linked, file, app_id), by = "file")
  unread <- setdiff(forms$file, parsed$file)
  if (length(unread) > 0) stop("Forms with no text layer and no hand reading: ", paste(unread, collapse = ", "))

  returns <- dplyr::bind_rows(parsed, by_hand) |>
    dplyr::mutate(dplyr::across(dplyr::all_of(measures), as.integer)) |>
    dplyr::arrange(dplyr::desc(file)) |>
    ## A form posted under another quarter's name is a duplicate of the file named for its quarter
    dplyr::group_by(app_id, fy, quarter) |>
    dplyr::mutate(duplicate_of = dplyr::if_else(dplyr::row_number() > 1, dplyr::first(file), NA_character_)) |>
    dplyr::ungroup() |>
    dplyr::arrange(app_id, fy, quarter, file)
  readr::write_csv(returns, here::here("data", "derived", "cic_quarterly_returns.csv"))
  cat("CIC quarterly returns:", nrow(returns), "forms;", sum(!is.na(returns$duplicate_of)), "duplicates\n")
}

build_screenshots <- function(raw_root) {
  # Redacted screenshots of original pages for ms/received.pdf ----
  ## Run with `make screenshots`; needs RTI_RAW (the Drive folder). Writes figs/shot_<id>.pdf.
  ## Each page is rendered to pixels, the boxes in data/hand/screenshots.csv are set to black in the
  ## pixels themselves, then the page is cropped. Only the cropped pixels are written: nothing under a
  ## box survives in the output, and no text layer is carried over.


  shots <- readr::read_csv(here::here("data", "hand", "screenshots.csv"), col_types = readr::cols(.default = "c"))
  max_px <- 900 # page width in pixels at most; output printed at 120 pixels an inch

  ## Drive paths for the reply files, found by the hashed path the manifest pins
  reply_paths <- shots |>
    dplyr::filter(source == "reply") |>
    dplyr::distinct(folder) |>
    dplyr::pull(folder) |>
    purrr::map_dfr(\(f) list_originals(raw_root, f)) |>
    dplyr::select(path_md5, path)

  locate <- function(row) {
    rel <- if (row$source == "linked") {
      if (grepl("(^/|\\.\\.)", row$file)) stop("Bad linked path: ", row$shot)
      file.path("linked_documents", row$file)
    } else {
      reply_paths$path[match(row$path_md5, reply_paths$path_md5)]
    }
    if (is.na(rel)) stop("Not found on Drive: ", row$shot)
    path <- file.path(raw_root, rel)
    if (unname(tools::md5sum(path)) != row$md5) stop("Checksum differs from the pin: ", row$shot)
    path
  }

  boxes <- function(x) {
    if (is.na(x) || x == "") {
      return(list())
    }
    lapply(strsplit(strsplit(x, ";")[[1]], " +"), \(b) as.numeric(b[b != ""]))
  }

  ## Percent box (x0 y0 x1 y1, from the top left) to pixel rows and columns
  px <- function(b, w, h) {
    list(
      rows = max(1, floor(b[2] / 100 * h)):min(h, ceiling(b[4] / 100 * h)),
      cols = max(1, floor(b[1] / 100 * w)):min(w, ceiling(b[3] / 100 * w))
    )
  }

  render_shot <- function(row) {
    path <- locate(row)
    page <- as.integer(row$page)
    width_pt <- pdftools::pdf_pagesize(path)$width[page]
    dpi <- min(100, max_px * 72 / width_pt)
    bmp <- pdftools::pdf_render_page(path, page = page, dpi = dpi, numeric = TRUE)
    img <- (bmp[, , 1] + bmp[, , 2] + bmp[, , 3]) / 3 # gray, height x width, 0 to 1
    h <- dim(img)[1]
    w <- dim(img)[2]
    for (b in boxes(row$redact)) {
      p <- px(b, w, h)
      img[p$rows, p$cols] <- 0
    }
    crop <- px(boxes(row$crop)[[1]], w, h)
    img <- img[crop$rows, crop$cols, drop = FALSE]
    if (row$rotate == "90") img <- t(img[rev(seq_len(nrow(img))), , drop = FALSE])
    out <- file.path(paths$figures, paste0("shot_", row$shot, ".pdf"))
    grDevices::pdf(out, width = ncol(img) / 120, height = nrow(img) / 120, title = row$shot)
    grid::grid.raster(img, interpolate = TRUE)
    grDevices::dev.off()
    out
  }

  for (i in seq_len(nrow(shots))) render_shot(shots[i, ])
  cat("Screenshots:", nrow(shots), "written to", paths$figures, "\n")
}

action <- commandArgs(trailingOnly = TRUE)
if (length(action) != 1L) stop("Choose one input task in the Makefile.")
switch(action,
  freeze = freeze_inputs(raw_directory()),
  manifest = write_manifest(raw_directory()),
  "verify-raw" = verify_raw(raw_directory()),
  "fetch-linked" = fetch_linked(raw_directory()),
  screenshots = build_screenshots(raw_directory()),
  stop("Unknown input task: ", action)
)
