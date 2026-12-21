to_date <- function(x) as.Date(dplyr::na_if(x, ""))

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

apply_decisions <- function(replies, decisions) {
  fields <- c(
    "response_date", "disposition", "granularity", "q3_sec25",
    "fee_inr", "clause_cited", "medium", "supplied_by_email"
  )
  if (anyDuplicated(replies$app_id)) stop("Duplicate reply before adjudication")
  if (!all(decisions$field %in% fields)) stop("Unknown field in coding decisions")
  if (!all(decisions$app_id %in% replies$app_id)) stop("Unknown application in coding decisions")

  # A review or recovered document can revise the initial disagreement ruling.
  # Two reviews of the same field need an explicit resolution.
  decisions <- decisions |>
    dplyr::mutate(review = round != "disagreement")
  if (anyNA(decisions$review) || anyDuplicated(decisions[c("app_id", "field", "review")])) {
    stop("Duplicate or missing decision stage for an application and field")
  }
  decisions <- decisions |>
    dplyr::arrange(dplyr::desc(review)) |>
    dplyr::distinct(app_id, field, .keep_all = TRUE) |>
    # When no printed date is legible, keep the recorded arrival date.
    dplyr::filter(field != "response_date" | !is.na(value))

  for (column in unique(decisions$field)) {
    updates <- decisions[decisions$field == column, ]
    rows <- match(updates$app_id, replies$app_id)
    replies[[column]][rows] <- updates$value
  }
  replies
}

summarize_later_replies <- function(replies) {
  # The first reply sets the date. The first office supplying information sets the content.
  replies |>
    dplyr::arrange(app_id, response_date) |>
    dplyr::group_by(app_id) |>
    dplyr::mutate(
      date_later_reply = dplyr::first(response_date),
      supplied = disposition %in% c("full", "partial")
    ) |>
    dplyr::slice_max(as.integer(supplied), n = 1, with_ties = FALSE) |>
    dplyr::ungroup() |>
    dplyr::transmute(
      app_id, date_later_reply,
      date_later_info = dplyr::if_else(supplied, response_date, as.Date(NA)),
      later_disposition = disposition, later_granularity = granularity,
      later_q3 = q3_sec25, later_clause = clause_cited
    )
}
