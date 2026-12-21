source("scripts/00_config.R")

raw_root <- path.expand(Sys.getenv("RTI_RAW"))
if (!nzchar(raw_root) || !dir.exists(raw_root)) stop("Set RTI_RAW to the shared Drive rti/ folder.")
freeze_dir <- file.path(raw_root, raw_freeze)

emails <- readr::read_rds(here::here("data", "private", "emails.rds"))
register <- readr::read_rds(here::here("data", "private", "ra_register.rds"))
assignments <- read_assignments()
overrides <- readr::read_csv(file.path(freeze_dir, "overrides.csv"),
  col_types = readr::cols(.default = "c"), show_col_types = FALSE
) |>
  dplyr::filter(!is.na(message_id), nzchar(message_id)) |>
  dplyr::transmute(message_id, app_id = stringr::str_to_upper(stringr::str_trim(application_id)))
fixes <- readr::read_csv(here::here("data", "hand", "match_fixes.csv"),
  col_types = readr::cols(.default = "c"), show_col_types = FALSE
)
check_message_matches(overrides, emails$msg_id, assignments$app_id)
check_message_matches(fixes, emails$msg_id, assignments$app_id)

private_stop <- normalize_name(paste(readLines(file.path(freeze_dir, "stop_terms.txt"), warn = FALSE),
  collapse = " "
))
stop_words <- c(match_stop_words, stringr::str_split(private_stop, " ")[[1]])

# Attachment text ----
cache_dir <- here::here("data", "private", "attachment_text")
dir.create(cache_dir, recursive = TRUE, showWarnings = FALSE)
manifest <- readr::read_csv(here::here("data", "raw_manifest.csv"), show_col_types = FALSE)
attachments <- find_pinned_originals(raw_root, "email_tracker/attachments", manifest)
attachment_paths <- file.path(raw_root, attachments$path)
if (!identical(unname(tools::md5sum(attachment_paths)), attachments$md5)) {
  stop("Email attachments differ from the frozen manifest")
}

read_attachment <- function(attachment) {
  paths <- attachment_paths[basename(attachment_paths) %in% attachment$saved_as]
  if (length(paths) != 1L) stop("Expected one pinned file per email attachment, found ", length(paths))
  read_attachment_text(paths, cache_dir)
}

# Indexes ----
links <- new.env(parent = emptyenv())
links$app_id <- rep("", nrow(emails))
links$method <- rep("", nrow(emails))
links$confidence <- rep("", nrow(emails))

registrations <- new.env(parent = emptyenv())
for (i in which(register$real_reg)) {
  add_registration(registrations, register$reg_no[i], register$app_id[i])
}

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

# A reviewed acknowledgment must inform subsequent matches. Audit fixes supersede Drive overrides.
assign_event(match(overrides$message_id, emails$msg_id), overrides$app_id, "override", "manual")
assign_event(match(fixes$message_id, emails$msg_id), fixes$app_id, "audit_fix", "manual")

recorded_ids <- register$app_id[register$has_reg]
person_by_app <- setNames(register$person, register$app_id)
people <- unique(register$person)

# 1. Acknowledgments: registration number, else the authority name the portal printed ----
for (i in which(emails$kind == "filing_ack")) {
  f <- emails$fields[[i]]
  reg <- dplyr::coalesce(f[["reg_no"]], "")
  if (!nzchar(links$app_id[i])) {
    hit <- match_registration(registrations, reg)
    if (nzchar(hit)) assign_event(i, hit, "reg_no", "high")
  }
  if (!nzchar(links$app_id[i])) {
    st <- emails$portal_state[i]
    pool_states <- if (nzchar(st) && st != "CENTRAL") st else c("DL", "MH")
    pool <- assignments |> dplyr::filter(state %in% pool_states)
    filer <- stringr::str_to_lower(dplyr::coalesce(f$filer_name, ""))
    named <- function(p) nzchar(filer) && stringr::str_detect(filer, stringr::fixed(p))
    person <- people[vapply(stringr::str_to_lower(people), named, TRUE)]
    if (length(person) == 1L) {
      mine <- pool |> dplyr::filter(dplyr::coalesce(person_by_app[app_id], "") == person)
      if (nrow(mine) > 0) pool <- mine
    }
    # A failure note is an entry, but cannot identify an application by number.
    open_rows <- pool |> dplyr::filter(!app_id %in% recorded_ids)
    if (nrow(open_rows) > 0) pool <- open_rows
    target <- normalize_name(f$authority)
    scores <- vapply(normalize_name(pool$office_name), \(o) compute_name_similarity(target, o), 0)
    ord <- order(-scores)
    if (!length(ord)) next
    clear_winner <- length(ord) == 1L || scores[ord[2]] < scores[ord[1]] - 0.05
    if (scores[ord[1]] >= 0.9 && clear_winner) {
      assign_event(i, pool$app_id[ord[1]], "authority_name", "medium")
    }
  }
  if (nzchar(links$app_id[i])) {
    add_registration(registrations, reg, links$app_id[i])
    add_pio(dplyr::coalesce(f$pio_email, ""), links$app_id[i])
  }
}

# 2. Transfers carry the old and new registration numbers ----
for (i in which(emails$kind == "transferred")) {
  f <- emails$fields[[i]]
  if (!nzchar(links$app_id[i])) {
    hit <- match_registration(registrations, f[["reg_no"]])
    if (!nzchar(hit)) next
    assign_event(i, hit, "reg_no", "high")
  }
  for (new_reg in unlist(f$new_reg_nos)) add_registration(registrations, new_reg, links$app_id[i])
}

# 3. Portal status mail by registration number ----
status_kinds <- c(
  "disposed", "returned", "rejected", "appeal_ack", "fee_demand", "document_required",
  "portal_other"
)
for (i in which(emails$kind %in% status_kinds & !nzchar(links$app_id))) {
  f <- emails$fields[[i]]
  numbers <- c(f[["reg_no"]], unlist(f$reg_nos))
  app_id <- match_registration(registrations, numbers)
  if (nzchar(app_id)) assign_event(i, app_id, "reg_no", "high")
}

# 4. Telangana acknowledgments carry no number: match on the filing time the RA recorded ----
tg_rows <- register |> dplyr::filter(stringr::str_starts(app_id, "TG"), !is.na(sheet_filing_at))
# The earliest acknowledgment claims the filing first. Equal timestamps use the message ID.
tg_ack <- emails$kind == "filing_ack_tg"
used <- links$app_id[tg_ack & nzchar(links$app_id)]
pending <- which(tg_ack & !nzchar(links$app_id))
for (i in pending[order(emails$at[pending], emails$msg_id[pending])]) {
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
  if (register$real_reg[i]) {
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
  attachment_texts <- purrr::map_chr(emails$attachments[[i]], read_attachment)
  numbers <- c(unlist(f$reg_nos), unlist(purrr::map(attachment_texts, extract_registration_numbers)))
  app_id <- match_registration(registrations, numbers)
  if (nzchar(app_id)) {
    assign_event(i, app_id, "reg_no_in_text", "high")
    next
  }
  cands <- get_pio(emails$sender[i])
  if (length(cands) == 1) {
    assign_event(i, cands, "pio_email", "high")
    next
  }
  blob <- paste(
    c(emails$sender_name[i], stringr::str_extract(emails$sender[i], "^[^@]*"), emails$subject[i], attachment_texts),
    collapse = " "
  )
  guess <- match_office_and_date(blob, filed_info, stop_words, restrict = cands)
  if (nzchar(guess)) assign_event(i, guess, "office_and_date", "low")
}

# Save ----
matched <- emails |> dplyr::mutate(
  app_id = links$app_id, method = links$method, confidence = links$confidence
)

## What a message is, where reading it contradicts its template: a transfer letter sent as an office
## email, or a letter about another filing. Kinds outside derived_kinds below leave events.csv.
event_kinds <- readr::read_csv(here::here("data", "hand", "event_kinds.csv"),
  col_types = readr::cols(.default = "c"), show_col_types = FALSE
)
stopifnot(!anyDuplicated(event_kinds$message_id), all(event_kinds$message_id %in% matched$msg_id))
hit <- match(matched$msg_id, event_kinds$message_id)
matched$kind[!is.na(hit)] <- event_kinds$kind[hit[!is.na(hit)]]
readr::write_rds(matched, here::here("data", "private", "events_matched.rds"))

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
