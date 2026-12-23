## Stop if the derived files were not built from the snapshot that 00_config.R declares
check_build_stamp(here::here(), raw_freeze, as_of)

status <- readr::read_csv(
  here::here("data", "derived", "status.csv"),
  col_types = readr::cols(.default = "c"), na = ""
)
coded <- read_hand("responses_coded.csv")
corrections <- read_hand("manual_corrections.csv")
calls <- read_hand("phone_calls.csv")

# Reply coding: first pass, second coding, adjudication ----
## Two coders read each reply independently. Where they disagreed, an adjudicator who could not tell
## them apart settled the field from the documents. See docs/design.md for the rules.
second <- read_hand("second_coding.csv")
adjudicated <- read_hand("coding_adjudicated.csv")

coded <- dplyr::bind_rows(
  coded,
  second |>
    dplyr::filter(!app_id %in% coded$app_id) |>
    dplyr::select(app_id, response_date, disposition, granularity, q3_sec25, fee_inr, clause_cited)
)
## A letter with no legible date keeps the first-pass date, which came from its arrival: a reply
## with an unclear date is still a reply
for (i in seq_len(nrow(adjudicated))) {
  field <- adjudicated$field[i]
  value <- adjudicated$value[i]
  if (field == "response_date" && is.na(value)) next
  coded[[field]][coded$app_id == adjudicated$app_id[i]] <- value
}

## A file that turned out to hold no reply from the office is not a coded reply
not_replies <- corrections |>
  dplyr::filter(action == "not_a_reply") |>
  dplyr::pull(app_id)
coded <- coded |> dplyr::filter(!app_id %in% not_replies)

# Hand corrections to coded replies ----
## Move a reply filed under the wrong application id
moves <- corrections |>
  dplyr::filter(action == "add_coded_reply_from") |>
  dplyr::select(to = app_id, from = value)

coded <- coded |>
  dplyr::left_join(moves, by = c("app_id" = "from")) |>
  dplyr::mutate(app_id = dplyr::coalesce(to, app_id)) |>
  dplyr::select(-to)

stopifnot(!any(duplicated(coded$app_id)))

# Assignments and randomization blocks ----
## Tamil Nadu: treatment balanced within department x tier, so the block is that stratum.
## Other states: the samplers shuffle over the whole batch (state x batch), so that is the block.
## Department group is a sampling stratum there, not a randomization block.
assignments <- read_assignments() |>
  dplyr::mutate(
    tn = state == "TN",
    legal = as.integer(treatment == "legal_salience"),
    block = dplyr::if_else(tn, stratum, paste(state, batch_id)),
    dept_group = paste(state, dept),
    phone_filer = as.integer(assigned_ra %in% c("RA2", "RA4"))
  )

stopifnot(!any(duplicated(assignments$app_id)), nrow(assignments) == 1665)

# Government function, coded from department and office names ----
code_function <- function(x) {
  x <- stringr::str_to_lower(x)
  dplyr::case_when(
    stringr::str_detect(x, "industrial safety|scheduled caste|scheduled tribe") ~ "Welfare, labour and food",
    stringr::str_detect(x, "transco|genco|kptcl|escom|electricity") ~ "Infrastructure and utilities",
    stringr::str_detect(x, paste0(
      "school|education|college|university|mahavidyalaya|institute of technology|",
      "polytechnic|\\bdiet\\b|public instruction|training institute|\\bbeo\\b|",
      "\\bdeo\\b|\\bddpi\\b|intermediate"
    )) ~ "Education",
    stringr::str_detect(x, paste0(
      "health|hospital|medical|ayush|ayurved|ismh|chikitsalaya|vaidya|aids ",
      "control|drugs control"
    )) ~ "Health",
    stringr::str_detect(x, paste0(
      "police|\\bhome\\b|prison|jail|\\bfire\\b|court|judge|\\blaw\\b|legal|",
      "lokayukta|excise|prohibition|vigilance"
    )) ~ "Police, justice and excise",
    stringr::str_detect(x, paste0(
      "panchayat|rural|zilla|\\brdpr|municipal|\\bdudc\\b|urban|housing|slum|",
      "town|city corporation|praja parishad|mandal parishad|development ",
      "authority|planning authority|\\bzp\\b"
    )) ~ "Local government and housing",
    stringr::str_detect(x, paste0(
      "revenue|tahsil|tehsil|collector|registration|stamps|\\bland|survey|",
      "\\bddlr\\b|\\bdr\\b|\\bsslr\\b|commercial tax|deputy commissioner|",
      "divisional commissioner|disaster"
    )) ~ "Revenue, land and registration",
    stringr::str_detect(x, paste0(
      "agri|animal|husba|veterinary|fisher|dairy|horticulture|sericulture|",
      "cooperat|co-operat|forest|environment|climate|pollution|mines|geology|",
      "natural resources|marketing|deputy registrar"
    )) ~ paste0(
      "Agriculture, cooperatives and environment"
    ),
    stringr::str_detect(x, paste0(
      "\\bpwd\\b|public works|roads|highway|irrigation|water|energy|\\bpower\\b|",
      "transport|\\brtc\\b|tgsrtc|ksrtc|\\brto\\b|minor ports|\\bcad\\b|sewerage"
    )) ~ "Infrastructure and utilities",
    stringr::str_detect(x, paste0(
      "welfare|tribal|women|child|\\bicds\\b|backward|minorit|disab|labour|",
      "\\blabor\\b|employment|skill|social|\\bsc\\b|\\bsc\\.|\\bobc\\b|\\bfcs\\b|",
      "food|civil supplies|consumer"
    )) ~ "Welfare, labour and food",
    TRUE ~ "Finance, industry and other"
  )
}

## First match wins. Tamil Nadu uses its department tree. Other states use the department group,
## and the office name only when the group alone is uninformative.
assignments <- assignments |>
  dplyr::mutate(
    function_dept = code_function(dept),
    function_office = code_function(office_name),
    function_name = dplyr::if_else(tn | function_dept != other_function, function_dept, function_office)
  ) |>
  dplyr::select(-function_dept, -function_office)

# Status from the original inputs ----
to_date <- function(x) as.Date(dplyr::na_if(x, ""))

applications <- status |>
  dplyr::transmute(app_id,
    filed = as.integer(filed),
    filing_date = to_date(filing_date),
    ack_date = to_date(ack_date),
    date_notice = to_date(first_response),
    first_response_kind, first_response_method, first_response_confidence,
    date_transfer = to_date(first_transfer_on),
    transferred_on = to_date(transferred_on),
    date_fee = to_date(first_fee_on),
    fee_demanded_on = to_date(fee_demanded_on),
    disposed_on = to_date(disposed_on),
    returned_on = to_date(returned_on),
    rejected_on = to_date(rejected_on),
    email_response_on = to_date(email_response_on),
    fee_amount_inr = as.numeric(fee_amount_inr),
    reg_cell,
    n_reply_pdfs = as.integer(n_reply_pdfs),
    n_receipts = as.integer(n_receipts),
    n_status_pages = as.integer(n_status_pages)
  )

## Portal reply recorded only in an RA note
added_notices <- corrections |>
  dplyr::filter(action == "add_portal_reply") |>
  dplyr::transmute(app_id, added = as.Date(value))

applications <- applications |>
  dplyr::left_join(added_notices, by = "app_id") |>
  dplyr::mutate(date_notice = pmin(date_notice, added, na.rm = TRUE)) |>
  dplyr::select(-added)

# Coded replies ----
coded_clean <- coded |>
  dplyr::transmute(app_id, authority,
    coded_response_date = to_date(response_date),
    medium, disposition, granularity, q3_sec25,
    fee_inr = as.numeric(fee_inr), fee_pages = as.numeric(fee_pages), fee_channel,
    supplied_by_email = as.integer(supplied_by_email),
    clause_cited, appeal_candidate = as.integer(appeal_candidate),
    confidence
  )

# Replies from other offices ----
## A transferred application can be answered by the office it went to, and a department can answer
## through several branches. The application is the unit (docs/coding.md): its first reply is the
## earliest from any office, and it supplied information if any office did. The coded reply above is
## the first office's; later replies from other offices are in data/hand/later_replies.csv.
later <- read_hand("later_replies.csv") |>
  dplyr::mutate(response_date = to_date(response_date)) |>
  dplyr::arrange(app_id, response_date)
later_by_app <- later |>
  dplyr::group_by(app_id) |>
  dplyr::summarise(
    date_later_reply = min(response_date),
    date_later_info = suppressWarnings(min(response_date[disposition %in% c("full", "partial")])),
    ## The content of the first reply that supplied information, else of the first reply
    pick = list(dplyr::coalesce(which(disposition %in% c("full", "partial"))[1], 1L)),
    later_disposition = disposition[pick[[1]]],
    later_granularity = granularity[pick[[1]]],
    later_q3 = q3_sec25[pick[[1]]],
    later_clause = dplyr::first(clause_cited),
    .groups = "drop"
  ) |>
  dplyr::mutate(date_later_info = dplyr::if_else(is.infinite(date_later_info), as.Date(NA), date_later_info)) |>
  dplyr::select(-pick)

# Merge ----
rti <- assignments |>
  dplyr::left_join(applications, by = "app_id") |>
  dplyr::left_join(coded_clean, by = "app_id") |>
  dplyr::left_join(later_by_app, by = "app_id") |>
  dplyr::mutate(
    coded = as.integer(!is.na(disposition)),
    date_doc = dplyr::if_else(coded == 1L, dplyr::coalesce(coded_response_date, date_notice), as.Date(NA)),
    doc_is_transfer = dplyr::coalesce(disposition == "transferred", FALSE),
    date_doc_info = dplyr::if_else(
      dplyr::coalesce(disposition %in% c("full", "partial"), FALSE), date_doc, as.Date(NA)
    ),
    ## A transfer letter carries no content, so the application takes the content of the reply that
    ## followed it
    replace_content = doc_is_transfer & !is.na(later_disposition),
    disposition = dplyr::if_else(replace_content, later_disposition, disposition),
    granularity = dplyr::if_else(replace_content, later_granularity, granularity),
    q3_sec25 = dplyr::if_else(replace_content, later_q3, q3_sec25),
    clause_cited = dplyr::if_else(replace_content, later_clause, clause_cited)
  )

stopifnot(nrow(rti) == 1665, all(later$app_id %in% coded$app_id))

# Outcome dates ----
## Any response: earliest office action of any kind.
## Reply: the same without transfers. Each event counts on its own: a transfer letter is not a reply,
## but it does not cancel a separate disposal, return, office email, fee demand or later reply.
## date_notice comes only from email, disposal, return and rejection events and from status pages,
## never from a transfer. Emails that turned out to be transfer letters are recoded in the hand file
## event_kinds.csv.
## Information supplied: coded full or partial by any office.
rti <- rti |>
  dplyr::mutate(
    date_any = pmin(date_notice, date_transfer, date_fee, date_doc, date_later_reply, na.rm = TRUE),
    date_reply = pmin(date_notice, date_fee, dplyr::if_else(doc_is_transfer, as.Date(NA), date_doc),
      date_later_reply,
      na.rm = TRUE
    ),
    date_info = pmin(date_doc_info, date_later_info, na.rm = TRUE),
    exposure = as.integer(as_of - filing_date),
    days_any = as.integer(date_any - filing_date),
    days_reply = as.integer(date_reply - filing_date),
    days_info = as.integer(date_info - filing_date),
    past30 = as.integer(dplyr::coalesce(exposure >= 30, FALSE))
  ) |>
  dplyr::select(
    -date_doc_info, -replace_content, -later_disposition, -later_granularity, -later_q3, -later_clause
  )

## Response by each horizon, defined only for applications exposed that long
for (h in horizons) {
  for (y in c("any", "reply", "info")) {
    days <- rti[[paste0("days_", y)]]
    rti[[paste0(y, "_", h)]] <- dplyr::case_when(
      is.na(rti$exposure) | rti$exposure < h ~ NA_real_,
      !is.na(days) & days <= h ~ 100,
      TRUE ~ 0
    )
  }
}

## Bound for the robustness table: treat a first response that rests only on a low-confidence email
## match as no response, even where a reply document is on file
rti <- rti |>
  dplyr::mutate(any_strict_30 = dplyr::if_else(
    dplyr::coalesce(first_response_confidence == "low", FALSE) & !is.na(any_30), 0, any_30
  ))

# Survival time ----
## Time to first response, right-censored at the data date. A same-day reply gets half a day.
rti <- rti |>
  dplyr::mutate(
    km_event = as.integer(!is.na(days_any)),
    km_time = pmax(dplyr::if_else(km_event == 1L, days_any, exposure), 0.5)
  )

# Status as of the data date ----
rti <- rti |>
  dplyr::mutate(
    outcome = dplyr::case_when(
      filed == 0L ~ NA_character_,
      disposition == "full" ~ "Full information",
      disposition == "partial" ~ "Partial information",
      disposition == "fee_pending" ~ "Fee demanded",
      disposition == "denied" ~ "Denied",
      disposition == "returned" ~ "Returned",
      disposition == "transferred" ~ "Transferred",
      !is.na(rejected_on) ~ "Denied",
      !is.na(returned_on) ~ "Returned",
      !is.na(date_fee) ~ "Fee demanded",
      !is.na(date_notice) ~ "Reply, not yet coded",
      !is.na(date_transfer) ~ "Transferred",
      TRUE ~ "No response"
    ),
    outcome = factor(outcome, levels = outcome_levels)
  )

# Filing cohorts ----
rti <- rti |>
  dplyr::mutate(
    filing_week = as.character(lubridate::floor_date(filing_date, "week", week_start = 1)),
    filing_month = format(filing_date, "%Y-%m")
  )

# Phone calls ----
## Only RA2 and RA4 could receive calls. Calls after the data date are left out.
calls_clean <- calls |>
  dplyr::mutate(call_date = to_date(call_date)) |>
  dplyr::filter(is.na(call_date) | call_date <= as_of) |>
  dplyr::transmute(app_id, call_date, call_type = type, phone_call = 1L)

rti <- rti |>
  dplyr::left_join(calls_clean, by = "app_id") |>
  dplyr::mutate(phone_call = dplyr::coalesce(phone_call, 0L))

# Labels ----
rti <- rti |>
  dplyr::mutate(
    state_name = factor(state_labels[state], levels = state_labels),
    as_of = as_of
  )

# Checks: stop if the numbers below move ----
stopifnot(
  sum(rti$filed) == 990,
  sum(!is.na(rti$filing_date)) == 990,
  sum(rti$past30) == 990,
  all(table(rti$state[rti$past30 == 1]) == c(DL = 44, KA = 149, MH = 61, TG = 211, TN = 525)),
  all(is.na(rti$days_any) | rti$days_any >= 0),
  all(is.na(rti$date_any) | rti$date_any <= as_of),
  all(rti$filed[!is.na(rti$date_any)] == 1L),
  all(rti$phone_filer[rti$phone_call == 1L] == 1L),
  all(rti$filed[rti$phone_call == 1L] == 1L),
  sum(rti$phone_call) == 10,
  sum(rti$coded) == 237,
  is.na(rti$disposition[rti$app_id == "TG-150"]),
  rti$disposition[rti$app_id == "TG-162"] == "full",
  is.na(rti$days_reply[rti$app_id == "KA-061"]),
  rti$days_reply[rti$app_id == "MH-005"] == 46,
  all(rti$legal[rti$tn] %in% c(0L, 1L))
)

# Save ----
readr::write_rds(rti, file.path(paths$derived, "analysis.rds"))
readr::write_csv(rti, file.path(paths$derived, "analysis.csv"), na = "")

## Crosswalk so the function coding can be reviewed by hand
rti |>
  dplyr::count(function_name, state, dept, name = "n_drawn") |>
  dplyr::arrange(function_name, state, dplyr::desc(n_drawn)) |>
  readr::write_csv(file.path(paths$derived, "function_crosswalk.csv"))

cat(
  "Analysis file:", nrow(rti), "applications,", sum(rti$filed), "filed,", sum(rti$past30),
  "past day 30\n"
)
