# Item-level reply coding ----
## docs/coding.md, "What each reply supplied, item by item", has the rules these functions enforce.

item_elements <- c(
  "register", "received", "disposed_30", "rejected_clause", "transferred", "pending",
  "by_month", "by_category", "by_subject", paste0("field_", letters[1:9]), "sec25"
)
item_status <- c(
  "supplied", "reported_zero", "not_held", "refused", "silent", "inspection_offered",
  "payment_offered", "referred_elsewhere", "transferred_away", "enclosure_missing", "unreadable",
  "fallback_used", "not_in_entries", "not_asked"
)
item_forms <- c("A", "B", "C", "narrative", "none")
item_usable <- c("stated", "derivable", "no")
usable_elements <- c(
  "received", "disposed_30", "rejected_clause", "transferred", "pending",
  "by_month", "by_category", "by_subject"
)
item_coverage <- c("full", "part", "unknown")
source_roles <- c("letter", "enclosure", "status_page", "email_body", "duplicate")
reply_roles <- c("original", "branch", "transferee")
request_asked <- c("asked", "implied", "fallback", "not_asked")
## Statuses that need no page: the letter did not ask. A silent row cites the reply it is silent in.
no_page_status <- "not_asked"
## Statuses that mean the office sent the content
sent_status <- c("supplied", "reported_zero")

read_hand <- function(name, root = here::here()) {
  readr::read_csv(file.path(root, "data", "hand", name),
    col_types = readr::cols(.default = "c"), na = "", show_col_types = FALSE
  )
}

read_item_tables <- function(root = here::here()) {
  list(
    requests = read_hand("requests.csv", root),
    replies = read_hand("replies.csv", root),
    links = read_hand("source_links.csv", root),
    items = read_hand("reply_items.csv", root),
    members = read_hand("archive_members.csv", root)
  )
}

## Letter template text, read from the pinned copies in data/letters.csv
read_letter <- function(version, arm, root = here::here()) {
  name <- paste0("letter_", version, "_", arm)
  path <- find_upstream_file(name, root, pins_file = "letters.csv")
  paste(readLines(path, warn = FALSE), collapse = "\n")
}

squish <- function(x) stringr::str_squish(x)

## Rows of requests.csv whose wording is not in both arms' pinned templates
check_request_wording <- function(requests, root = here::here()) {
  quoted <- dplyr::filter(requests, !is.na(wording))
  texts <- purrr::map(unique(quoted$letter_version), \(v) {
    squish(c(read_letter(v, "plain", root), read_letter(v, "legal_salience", root)))
  }) |> rlang::set_names(unique(quoted$letter_version))
  found <- purrr::map2_lgl(quoted$letter_version, quoted$wording, \(v, w) {
    all(stringr::str_detect(texts[[v]], stringr::fixed(squish(w))))
  })
  quoted[!found, ]
}

## Every problem found in the item tables, one line each. An empty result means they are consistent.
## `applications` is the analysis file: it supplies each application's letter version.
validate_items <- function(tabs, applications, manifest) {
  problems <- character()
  add <- function(cond, msg) if (isTRUE(any(cond, na.rm = TRUE))) problems <<- c(problems, msg)
  bad_values <- function(x, allowed) !is.na(x) & !x %in% allowed
  it <- tabs$items
  rp <- tabs$replies
  ln <- tabs$links

  add(bad_values(tabs$requests$asked, request_asked), "requests: unknown asked value")
  add(bad_values(it$element, item_elements) | is.na(it$element), "items: unknown element")
  add(bad_values(it$status, item_status) | is.na(it$status), "items: unknown status")
  add(bad_values(it$form, item_forms), "items: unknown form")
  add(bad_values(it$usable, item_usable), "items: unknown usable value")
  add(bad_values(it$coverage, item_coverage), "items: unknown coverage value")
  add(bad_values(ln$role, source_roles), "links: unknown role")
  add(bad_values(rp$office_role, reply_roles), "replies: unknown office role")
  add(it$element == "register" & is.na(it$form), "items: a register row has no form")
  ## Pages and checksums reach file names and a shell command in build_item_review.R
  add(!is.na(it$page) & !grepl("^[0-9]+$", it$page), "items: page is not a single page number")
  add(!is.na(it$source_md5) & !grepl("^[0-9a-f]{32}$", it$source_md5), "items: source_md5 is not a checksum")
  add(
    !grepl("^[0-9a-f]{32}$", ln$md5) | !grepl("^[0-9a-f]{32}$", ln$path_md5),
    "links: md5 or path_md5 is not a checksum"
  )
  add(it$element %in% usable_elements & is.na(it$usable), "items: a measure row has no usable value")
  add(!it$element %in% usable_elements & !is.na(it$usable), "items: usable given on a row that is not a measure")
  ## Stated means the number is printed: a phrase such as "within 30 days" is not a figure
  measures <- setdiff(usable_elements, c("by_month", "by_category", "by_subject"))
  add(it$element %in% measures & it$usable %in% "stated" & is.na(it$value), "items: stated measure with no number")
  add(
    it$element == "sec25" & !is.na(it$return_year) & it$status != "supplied",
    "items: return year on a return not supplied"
  )
  add(it$element != "register" & !is.na(it$form), "items: form given on a row that is not the register")
  add(is.na(it$coded_by) | is.na(rp$coded_by[match(it$reply_id, rp$reply_id)]), "items or replies: no coder")
  add(duplicated(it[c("reply_id", "element")]), "items: a reply has an element twice")
  add(duplicated(rp$reply_id), "replies: duplicate reply_id")
  add(!it$reply_id %in% rp$reply_id, "items: reply_id not in replies")
  add(it$app_id != rp$app_id[match(it$reply_id, rp$reply_id)], "items: app_id differs from the reply's")
  add(!rp$app_id %in% applications$app_id[applications$filed == 1L], "replies: application not filed")

  ## Sources: every cited document is linked to the reply, and every linked file is pinned
  cited <- !it$status %in% no_page_status
  add(cited & (is.na(it$source_md5) | is.na(it$page)), "items: a row with content cites no source and page")
  key <- paste(it$reply_id, it$source_md5)
  add(cited & !key %in% paste(ln$reply_id, ln$md5), "items: cited source not linked to its reply")
  ## A linked file is pinned itself, or is a member of a pinned archive (cited by the archive's key)
  members <- tabs$members %||% dplyr::tibble(archive_md5 = character(), md5 = character())
  in_archive <- dplyr::inner_join(
    dplyr::select(members, md5, archive_md5), dplyr::select(manifest, archive_md5 = md5, path_md5),
    by = "archive_md5"
  )
  pinned <- c(paste(manifest$md5, manifest$path_md5), paste(in_archive$md5, in_archive$path_md5))
  add(!paste(ln$md5, ln$path_md5) %in% pinned, "links: file not pinned in the manifest")
  add(!members$archive_md5 %in% manifest$md5, "members: archive not pinned in the manifest")
  add(!ln$reply_id %in% rp$reply_id, "links: reply_id not in replies")

  ## Completeness: each reply has a row for every element, and not_asked matches the letter
  version <- applications$template_version[match(rp$app_id, applications$app_id)]
  needed <- tidyr::expand_grid(reply_id = rp$reply_id, element = item_elements)
  have <- paste(it$reply_id, it$element)
  add(!paste(needed$reply_id, needed$element) %in% have, "items: a reply is missing an element row")
  asked <- tabs$requests |> dplyr::select(letter_version, element, asked)
  joined <- it |>
    dplyr::mutate(letter_version = version[match(reply_id, rp$reply_id)]) |>
    dplyr::left_join(asked, by = c("letter_version", "element"))
  add(is.na(joined$asked), "items: element not in requests.csv for the letter version")
  add(joined$status == "not_asked" & joined$asked != "not_asked", "items: not_asked on an element the letter asked for")
  add(
    joined$status != "not_asked" & joined$asked == "not_asked",
    "items: an element the letter did not ask for is coded"
  )
  problems
}

## One row per application. Combines the replies: the best any office gave counts.
summarize_items <- function(tabs) {
  it <- tabs$items
  pick <- function(el) dplyr::filter(it, element == el)
  usable_number <- \(el) {
    pick(el) |>
      dplyr::group_by(app_id) |>
      dplyr::summarize(ok = any(status %in% sent_status & usable %in% c("stated", "derivable")), .groups = "drop") |>
      dplyr::rename(!!el := ok)
  }
  register <- pick("register") |>
    dplyr::group_by(app_id) |>
    dplyr::summarize(
      register_form = dplyr::first(item_forms[sort(match(form, item_forms))]),
      coverage_part = all(coverage %in% "part" | !status %in% sent_status),
      .groups = "drop"
    )
  ret <- pick("sec25") |>
    dplyr::group_by(app_id) |>
    dplyr::summarize(
      return_status = dplyr::case_when(
        any(status == "supplied" & !is.na(return_year)) ~ "supplied",
        any(status == "not_held") ~ "not_held",
        any(status == "supplied") ~ "part_year",
        TRUE ~ dplyr::first(status)
      ),
      return_year = dplyr::first(return_year[!is.na(return_year)]),
      .groups = "drop"
    )
  ## Strict: every element the letter asked for was sent or answered by an accepted fallback
  strict <- it |>
    dplyr::group_by(app_id, element) |>
    dplyr::summarize(
      met = any(
        status %in% c(sent_status, "fallback_used", "not_asked", "not_in_entries") |
          (element == "sec25" & status == "not_held")
      ),
      .groups = "drop"
    ) |>
    dplyr::group_by(app_id) |>
    dplyr::summarize(strict_met = all(met), .groups = "drop")
  counts <- it |>
    dplyr::group_by(app_id) |>
    dplyr::summarize(
      n_replies = dplyr::n_distinct(reply_id),
      any_sent = any(status %in% sent_status),
      n_enclosure_missing = sum(status == "enclosure_missing"),
      n_refused = sum(status == "refused"),
      n_checked = sum(!is.na(checked_by)), n_rows = dplyr::n(),
      .groups = "drop"
    )
  counts |>
    dplyr::left_join(register, by = "app_id") |>
    dplyr::left_join(usable_number("received"), by = "app_id") |>
    dplyr::left_join(usable_number("disposed_30"), by = "app_id") |>
    dplyr::left_join(ret, by = "app_id") |>
    dplyr::left_join(strict, by = "app_id") |>
    dplyr::mutate(
      register_core = received & disposed_30 & !coverage_part,
      return_ok = return_status %in% c("supplied", "not_held"),
      disposition_items = dplyr::case_when(
        register_core & return_ok ~ "full", any_sent ~ "partial", TRUE ~ "none_sent"
      ),
      disposition_strict = dplyr::case_when(
        strict_met & register_core & return_ok ~ "full", any_sent ~ "partial", TRUE ~ "none_sent"
      )
    )
}

## Join the summary to the application file, refusing a join that changes the row count
join_items <- function(applications, summary) {
  if (anyDuplicated(summary$app_id)) stop("Item summary has an application twice")
  out <- dplyr::left_join(applications, summary, by = "app_id")
  if (nrow(out) != nrow(applications)) stop("Joining the item summary changed the application count")
  out
}
