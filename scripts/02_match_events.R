match_events <- function(raw_root, emails, register) {
  freeze_dir <- file.path(raw_root, raw_freeze)

  assignments <- read_assignments()
  overrides <- readr::read_csv(file.path(freeze_dir, "overrides.csv"),
    col_types = readr::cols(.default = "c"), show_col_types = FALSE
  ) |>
    dplyr::filter(!is.na(message_id), nzchar(message_id)) |>
    dplyr::mutate(application_id = stringr::str_to_upper(stringr::str_trim(application_id)))
  private_stop <- normalize_name(paste(readLines(file.path(freeze_dir, "stop_terms.txt"), warn = FALSE),
    collapse = " "
  ))
  stop_words <- c(match_stop_words, stringr::str_split(private_stop, " ")[[1]])

  # Attachment text ----
  ## pdftotext first, English OCR when the text layer is empty. Cached in data/private/.
  text_cache <- here::here("data", "private", "attachment_text")
  dir.create(text_cache, recursive = TRUE, showWarnings = FALSE)
  attachment_files <- list.files(
    file.path(raw_root, "email_tracker", "attachments"),
    recursive = TRUE, full.names = TRUE
  )

  attachment_text <- function(a) {
    cache <- file.path(text_cache, paste0(a$drive_id, ".txt"))
    if (file.exists(cache)) {
      return(paste(readLines(cache, warn = FALSE), collapse = "\n"))
    }
    path <- attachment_files[basename(attachment_files) == dplyr::coalesce(a$saved_as, "\001")]
    if (length(path) == 0) {
      return("")
    }
    path <- path[1]
    text <- ""
    if (stringr::str_detect(path, stringr::regex("\\.pdf$", ignore_case = TRUE))) {
      pdf_args <- c("-layout", shQuote(path), "-")
      text <- paste(system2("pdftotext", pdf_args, stdout = TRUE, stderr = FALSE), collapse = "\n")
      if (nchar(stringr::str_remove_all(text, "\\s")) < 50 && nzchar(Sys.which("tesseract"))) {
        tmp <- tempfile("ocr")
        dir.create(tmp)
        system2("pdftoppm", c("-r", "150", "-l", "3", "-png", shQuote(path), file.path(tmp, "p")),
          stdout = FALSE, stderr = FALSE
        )
        pages <- sort(list.files(tmp, "p.*\\.png$", full.names = TRUE))
        text <- paste(unlist(purrr::map(pages, function(p) {
          system2("tesseract", c(shQuote(p), "stdout", "-l", "eng"), stdout = TRUE, stderr = FALSE)
        })), collapse = "\n")
        unlink(tmp, recursive = TRUE)
      }
    }
    writeLines(text, cache)
    text
  }

  # Indexes ----
  links <- new.env(parent = emptyenv())
  links$app_id <- rep("", nrow(emails))
  links$method <- rep("", nrow(emails))
  links$confidence <- rep("", nrow(emails))

  reg_index <- new.env(parent = emptyenv())
  set_reg <- function(reg, aid) {
    if (nzchar(reg) && !exists(reg, envir = reg_index, inherits = FALSE)) {
      assign(reg, aid, envir = reg_index)
    }
  }
  get_reg <- function(reg) {
    if (nzchar(reg) && exists(reg, envir = reg_index, inherits = FALSE)) {
      get(reg, envir = reg_index)
    } else {
      ""
    }
  }
  for (i in seq_len(nrow(register))) set_reg(register$reg_no[i], register$app_id[i])

  pio_index <- new.env(parent = emptyenv())
  add_pio <- function(email, aid) {
    if (nzchar(email)) assign(email, dplyr::union(get_pio(email), aid), envir = pio_index)
  }
  get_pio <- function(email) {
    if (nzchar(email) && exists(email, envir = pio_index, inherits = FALSE)) {
      get(email, envir = pio_index)
    } else {
      character()
    }
  }
  for (i in seq_len(nrow(register))) {
    for (e in register$pio_emails[[i]]) add_pio(e, register$app_id[i])
  }

  assign_event <- function(i, aid, how, conf) {
    links$app_id[i] <- aid
    links$method[i] <- how
    links$confidence[i] <- conf
  }

  reg_by_app <- setNames(register$reg_no, register$app_id)
  person_by_app <- setNames(register$person, register$app_id)
  people <- unique(register$person)

  # 1. Acknowledgments: registration number, else the authority name the portal printed ----
  for (i in which(emails$kind == "filing_ack")) {
    f <- emails$fields[[i]]
    reg <- dplyr::coalesce(f$reg_no, "")
    hit <- get_reg(reg)
    if (nzchar(hit)) {
      assign_event(i, hit, "reg_no", "high")
    } else {
      st <- emails$portal_state[i]
      pool_states <- if (nzchar(st) && st != "CENTRAL") st else c("DL", "MH")
      pool <- assignments |> dplyr::filter(state %in% pool_states)
      filer <- stringr::str_to_lower(dplyr::coalesce(f$filer_name, ""))
      named <- function(p) nzchar(filer) && stringr::str_detect(filer, stringr::fixed(p))
      person <- people[vapply(stringr::str_to_lower(people), named, TRUE)]
      if (length(person) > 0) {
        mine <- pool |> dplyr::filter(dplyr::coalesce(person_by_app[app_id], "") == person[1])
        if (nrow(mine) > 0) pool <- mine
      }
      open_rows <- pool |> dplyr::filter(!nzchar(dplyr::coalesce(reg_by_app[app_id], "")))
      if (nrow(open_rows) > 0) pool <- open_rows
      target <- normalize_name(f$authority)
      scores <- vapply(normalize_name(pool$office_name), \(o) compute_name_similarity(target, o), 0)
      ord <- order(-scores)
      clear_winner <- length(ord) == 1 || scores[ord[2]] < scores[ord[1]] - 0.05
      if (length(ord) > 0 && scores[ord[1]] >= 0.9 && clear_winner) {
        assign_event(i, pool$app_id[ord[1]], "authority_name", "medium")
      }
    }
    if (nzchar(links$app_id[i])) {
      set_reg(reg, links$app_id[i])
      add_pio(dplyr::coalesce(f$pio_email, ""), links$app_id[i])
    }
  }

  # 2. Transfers carry the old and new registration numbers ----
  for (i in which(emails$kind == "transferred")) {
    f <- emails$fields[[i]]
    hit <- get_reg(dplyr::coalesce(f$reg_no, ""))
    if (nzchar(hit)) {
      assign_event(i, hit, "reg_no", "high")
      for (new_reg in unlist(f$new_reg_nos)) set_reg(new_reg, hit)
    }
  }

  # 3. Portal status mail by registration number ----
  status_kinds <- c(
    "disposed", "returned", "rejected", "appeal_ack", "fee_demand", "document_required",
    "portal_other"
  )
  for (i in which(emails$kind %in% status_kinds & !nzchar(links$app_id))) {
    f <- emails$fields[[i]]
    hits <- vapply(c(dplyr::coalesce(f$reg_no, ""), unlist(f$reg_nos)), get_reg, "")
    hits <- hits[nzchar(hits)]
    if (length(hits) > 0) assign_event(i, hits[[1]], "reg_no", "high")
  }

  # 4. Telangana acknowledgments carry no number: match on the filing time the RA recorded ----
  tg_rows <- register |> dplyr::filter(stringr::str_starts(app_id, "TG"), !is.na(sheet_filing_at))
  used <- character()
  for (i in which(emails$kind == "filing_ack_tg")) {
    open_tg <- tg_rows |> dplyr::filter(!app_id %in% used)
    if (nrow(open_tg) == 0) next
    gaps <- abs(as.numeric(difftime(open_tg$sheet_filing_at, emails$at[i], units = "secs")))
    ord <- order(gaps, open_tg$app_id)
    ord <- ord[gaps[ord] <= 180]
    if (length(ord) >= 1 && (length(ord) == 1 || gaps[ord[2]] - gaps[ord[1]] > 60)) {
      assign_event(i, open_tg$app_id[ord[1]], "tg_filing_time", "medium")
      used <- c(used, open_tg$app_id[ord[1]])
    }
  }

  # 5. Mail from people and offices ----
  filed_info <- list()
  for (i in seq_len(nrow(register))) {
    if (nzchar(register$reg_no[i])) {
      aid <- register$app_id[i]
      office <- assignments$office_name[match(aid, assignments$app_id)]
      filed_info[[aid]] <- list(
        office = dplyr::coalesce(office, ""),
        dates = as.character(na.omit(register$sheet_filing_date[i]))
      )
    }
  }
  for (i in which(emails$kind == "filing_ack" & nzchar(links$app_id))) {
    aid <- links$app_id[i]
    if (is.null(filed_info[[aid]])) {
      office <- assignments$office_name[match(aid, assignments$app_id)]
      filed_info[[aid]] <- list(office = dplyr::coalesce(office, ""), dates = character())
    }
    filed_info[[aid]]$dates <- dplyr::union(filed_info[[aid]]$dates, as.character(emails$date[i]))
  }

  for (i in which(emails$kind %in% c("pio_email", "sent_by_us") & !nzchar(links$app_id))) {
    f <- emails$fields[[i]]
    atts <- emails$attachments[[i]]
    texts <- vapply(atts, attachment_text, "")
    regs <- c(unlist(f$reg_nos), unlist(purrr::map(texts, extract_registration_numbers)))
    hits <- vapply(as.character(regs), get_reg, "")
    hits <- hits[nzchar(hits)]
    if (length(hits) > 0) {
      assign_event(i, hits[[1]], "reg_no_in_text", "high")
      next
    }
    cands <- get_pio(emails$sender[i])
    if (length(cands) == 1) {
      assign_event(i, cands, "pio_email", "high")
      next
    }
    blob <- paste(
      c(emails$sender_name[i], stringr::str_extract(emails$sender[i], "^[^@]*"), emails$subject[i], texts),
      collapse = " "
    )
    guess <- match_office_and_date(blob, filed_info, stop_words, restrict = cands)
    if (nzchar(guess)) assign_event(i, guess, "office_and_date", "low")
  }

  # 6. Hand overrides have the last word ----
  hit <- match(emails$msg_id, overrides$message_id)
  for (i in which(!is.na(hit))) {
    assign_event(
      i, overrides$application_id[hit[i]], "override",
      "manual"
    )
  }

  # 7. Fixes from reading unmatched mail during the data audit ----
  fixes <- readr::read_csv(here::here("data", "hand", "match_fixes.csv"),
    col_types = readr::cols(.default = "c"), show_col_types = FALSE
  )
  hit <- match(emails$msg_id, fixes$message_id)
  for (i in which(!is.na(hit))) assign_event(i, fixes$app_id[hit[i]], "audit_fix", "manual")
  stopifnot(all(fixes$message_id %in% emails$msg_id))

  # Save ----
  matched <- emails |> dplyr::mutate(
    app_id = links$app_id, method = links$method, confidence = links$confidence
  )

  ## What a message is, where reading it contradicts its template: a transfer letter sent as an office
  ## email, or a letter about another filing. Kinds outside derived_kinds below leave events.csv.
  event_kinds <- readr::read_csv(here::here("data", "hand", "event_kinds.csv"),
    col_types = readr::cols(.default = "c"), show_col_types = FALSE
  )
  stopifnot(all(event_kinds$message_id %in% matched$msg_id))
  hit <- match(matched$msg_id, event_kinds$message_id)
  matched$kind[!is.na(hit)] <- event_kinds$kind[hit[!is.na(hit)]]

  derived_kinds <- c(
    "filing_ack", "filing_ack_tg", "transferred", "disposed", "returned", "rejected", "pio_email",
    "fee_demand", "appeal_ack", "document_required"
  )
  events_out <- matched |>
    dplyr::filter(kind %in% derived_kinds) |>
    dplyr::transmute(
      msg_id, date, kind, app_id, method, confidence,
      has_attachment = lengths(attachments) > 0,
      mentions_fee = purrr::map_lgl(fields, \(x) isTRUE(x$mentions_fee)),
      fee_amount_inr = purrr::map_chr(fields, \(x) dplyr::coalesce(x$amount_inr, ""))
    )
  readr::write_csv(events_out, here::here("data", "derived", "events.csv"), na = "")

  print(events_out |> dplyr::mutate(matched = nzchar(dplyr::coalesce(app_id, ""))) |> dplyr::count(kind, matched))
  print(dplyr::count(dplyr::filter(events_out, nzchar(dplyr::coalesce(app_id, ""))), method, confidence))
}

build_status <- function(raw_root, register) {
  events <- readr::read_csv(here::here("data", "derived", "events.csv"),
    col_types = readr::cols(date = "D", .default = "c"), show_col_types = FALSE, na = ""
  ) |>
    dplyr::filter(!is.na(app_id), nzchar(app_id))
  manifest <- readr::read_csv(here::here("data", "raw_manifest.csv"), show_col_types = FALSE)
  assignments <- read_assignments()

  response_kinds <- c("pio_email", "disposed", "returned", "rejected")

  first_date <- function(kinds) {
    picked <- events |> dplyr::filter(kind %in% kinds)
    if (nrow(picked) == 0) {
      return(dplyr::tibble(app_id = character(), value = as.Date(character())))
    }
    picked |>
      dplyr::group_by(app_id) |>
      dplyr::summarise(value = min(date), .groups = "drop")
  }
  last_date <- function(kinds) {
    picked <- events |> dplyr::filter(kind %in% kinds)
    if (nrow(picked) == 0) {
      return(dplyr::tibble(app_id = character(), value = as.Date(character())))
    }
    picked |>
      dplyr::group_by(app_id) |>
      dplyr::summarise(value = max(date), .groups = "drop")
  }
  add_date <- function(applications, ev, name) {
    applications |>
      dplyr::left_join(ev, by = "app_id") |>
      dplyr::rename(!!name := value)
  }

  ## The first acknowledgment, and which message gave the first response
  ack <- events |>
    dplyr::filter(kind %in% c("filing_ack", "filing_ack_tg")) |>
    dplyr::group_by(app_id) |>
    dplyr::slice(1) |>
    dplyr::ungroup() |>
    dplyr::transmute(app_id, ack_date = date, ack_method = method)

  response_events <- events |> dplyr::filter(kind %in% response_kinds)
  first_any <- response_events |>
    dplyr::arrange(app_id, date) |>
    dplyr::group_by(app_id) |>
    dplyr::slice(1) |>
    dplyr::ungroup() |>
    dplyr::transmute(app_id,
      first_email_response = date, first_response_kind = kind,
      first_response_method = method, first_response_confidence = confidence
    )
  first_strict <- response_events |>
    dplyr::filter(confidence != "low") |>
    dplyr::group_by(app_id) |>
    dplyr::summarise(first_email_response_strict = min(date), .groups = "drop")

  fee_amount <- events |>
    dplyr::filter(kind == "fee_demand") |>
    dplyr::group_by(app_id) |>
    dplyr::slice(1) |>
    dplyr::ungroup() |>
    dplyr::transmute(app_id, fee_amount_inr)

  # Documents in the archive ----
  count_docs <- function(folder, name) {
    docs <- find_pinned_originals(raw_root, folder, manifest) |>
      dplyr::mutate(app_id = id_from_name(path)) |>
      dplyr::filter(!is.na(app_id))
    if (folder == "rti responses") {
      misfiled <- readr::read_csv(here::here("data", "hand", "misfiled_replies.csv"), show_col_types = FALSE)
      docs <- dplyr::anti_join(docs, misfiled, by = c("app_id", "md5"))
    }
    dplyr::count(docs, app_id, name = name)
  }

  # Portal status pages ----
  ## An action shown on a status page counts like the matching portal email. A page saying the fee
  ## was never paid, with no action on any page, means the application never reached an officer.
  status_pages <- readr::read_csv(here::here("data", "derived", "status_pages.csv"),
    col_types = readr::cols(action_date = "D", .default = "c"), show_col_types = FALSE
  )
  page_first <- function(kinds, name) {
    status_pages |>
      dplyr::filter(status %in% kinds, !is.na(action_date)) |>
      dplyr::group_by(app_id) |>
      dplyr::summarise(!!name := min(action_date), .groups = "drop")
  }
  office_action <- c("disposed", "returned", "rejected", "transferred", "fee_demand")
  fee_unpaid <- status_pages |>
    dplyr::group_by(app_id) |>
    dplyr::summarise(fee_unpaid = any(status == "fee_unpaid") & !any(status %in% office_action), .groups = "drop")

  # One row per application ----
  status <- assignments |>
    dplyr::transmute(app_id, state) |>
    dplyr::left_join(
      register |>
        dplyr::transmute(app_id, group,
          reg_cell = dplyr::case_when(real_reg ~ "number", has_reg ~ "text", TRUE ~ "empty"),
          sheet_filing_date, sheet_response_date
        ),
      by = "app_id"
    ) |>
    dplyr::left_join(ack, by = "app_id") |>
    add_date(first_date("transferred"), "first_transfer_on") |>
    add_date(last_date("transferred"), "transferred_on") |>
    add_date(first_date("fee_demand"), "first_fee_on") |>
    add_date(last_date("fee_demand"), "fee_demanded_on") |>
    add_date(first_date("disposed"), "disposed_on") |>
    add_date(first_date("returned"), "returned_on") |>
    add_date(first_date("rejected"), "rejected_on") |>
    add_date(first_date("pio_email"), "email_response_on") |>
    add_date(first_date("appeal_ack"), "appeal_filed_on") |>
    dplyr::left_join(first_any, by = "app_id") |>
    dplyr::left_join(first_strict, by = "app_id") |>
    dplyr::left_join(fee_amount, by = "app_id") |>
    dplyr::left_join(count_docs("rti responses", "n_reply_pdfs"), by = "app_id") |>
    dplyr::left_join(count_docs("Filed_RTI", "n_receipts"), by = "app_id") |>
    dplyr::left_join(count_docs("RTI Status", "n_status_pages"), by = "app_id") |>
    dplyr::left_join(page_first("disposed", "page_disposed_on"), by = "app_id") |>
    dplyr::left_join(page_first("returned", "page_returned_on"), by = "app_id") |>
    dplyr::left_join(page_first("rejected", "page_rejected_on"), by = "app_id") |>
    dplyr::left_join(page_first("transferred", "page_transfer_on"), by = "app_id") |>
    dplyr::left_join(page_first("fee_demand", "page_fee_on"), by = "app_id") |>
    dplyr::left_join(fee_unpaid, by = "app_id") |>
    dplyr::mutate(
      disposed_on = pmin(disposed_on, page_disposed_on, na.rm = TRUE),
      returned_on = pmin(returned_on, page_returned_on, na.rm = TRUE),
      rejected_on = pmin(rejected_on, page_rejected_on, na.rm = TRUE),
      first_transfer_on = pmin(first_transfer_on, page_transfer_on, na.rm = TRUE),
      first_fee_on = pmin(first_fee_on, page_fee_on, na.rm = TRUE),
      page_response = pmin(page_disposed_on, page_returned_on, page_rejected_on, na.rm = TRUE),
      fee_unpaid = dplyr::coalesce(fee_unpaid, FALSE)
    ) |>
    dplyr::select(-page_disposed_on, -page_returned_on, -page_rejected_on, -page_transfer_on, -page_fee_on) |>
    dplyr::mutate(
      ## Filed means a real registration number on the sheet, a portal acknowledgment, or a portal
      ## decision on the application (a portal cannot dispose of, return or reject an application it
      ## never registered). A note typed into the number cell does not count, nor does a submission
      ## whose fee was never paid, since the portal never sends it to an officer.
      registered = dplyr::coalesce(reg_cell == "number", FALSE) | !is.na(ack_date) |
        !is.na(disposed_on) | !is.na(returned_on) | !is.na(rejected_on),
      filed = as.integer(registered & !fee_unpaid),
      filing_date = dplyr::if_else(filed == 1L, dplyr::coalesce(ack_date, sheet_filing_date), as.Date(NA)),
      filing_date_source = dplyr::case_when(
        filed == 0L ~ "",
        !is.na(ack_date) ~ "portal acknowledgment",
        !is.na(sheet_filing_date) ~ "RA sheet",
        TRUE ~ "missing"
      ),
      first_response = pmin(first_email_response, sheet_response_date, page_response, na.rm = TRUE),
      first_response_strict = pmin(first_email_response_strict, sheet_response_date, page_response, na.rm = TRUE),
      n_reply_pdfs = dplyr::coalesce(n_reply_pdfs, 0L),
      n_receipts = dplyr::coalesce(n_receipts, 0L),
      n_status_pages = dplyr::coalesce(n_status_pages, 0L)
    ) |>
    dplyr::arrange(app_id)

  stopifnot(nrow(status) == nrow(assignments), !anyDuplicated(status$app_id))
  readr::write_csv(status, here::here("data", "derived", "status.csv"), na = "")

  # Frame sizes ----
  read_frame <- function(name) {
    readr::read_csv(find_upstream_file(name), col_types = readr::cols(.default = "c"), show_col_types = FALSE)
  }
  ## Gaurav's frame spans six states; only its Tamil Nadu rows are used
  tn_frame <- read_frame("tn_frame") |> dplyr::filter(state == "Tamil Nadu")
  tn_frame_tiers <- dplyr::count(tn_frame, tier = level_label, name = "frame_n")
  dm <- read_frame("dm_frame")
  state_col <- dplyr::intersect(c("State", "state"), names(dm))[1]
  frame_sizes <- dplyr::tibble(
    state = state_order,
    frame_n = c(
      sum(tn_frame_tiers$frame_n),
      nrow(read_frame("tg_frame")),
      nrow(read_frame("ka_frame")),
      sum(dm[[state_col]] %in% c("Delhi", "DL")),
      sum(dm[[state_col]] %in% c("Maharashtra", "MH"))
    )
  )
  readr::write_csv(tn_frame_tiers, here::here("data", "derived", "tn_frame_tiers.csv"))
  readr::write_csv(frame_sizes, here::here("data", "derived", "frame_sizes.csv"))

  print(dplyr::count(status, state, filed))
  print(dplyr::count(dplyr::filter(status, filed == 1L), filing_date_source))
  print(dplyr::count(status, first_response_confidence))
}
