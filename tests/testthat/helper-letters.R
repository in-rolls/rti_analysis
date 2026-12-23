## Letter template text, read from the pinned copies in data/letters.csv
read_letter <- function(version, arm, root = here::here()) {
  name <- paste0("letter_", version, "_", arm)
  path <- find_upstream_file(name, root, pins_file = "letters.csv")
  paste(readLines(path, warn = FALSE), collapse = "\n")
}

## Rows of requests.csv whose wording is not in both arms' pinned templates
check_request_wording <- function(requests, root = here::here()) {
  quoted <- dplyr::filter(requests, !is.na(wording))
  texts <- purrr::map(unique(quoted$letter_version), \(v) {
    stringr::str_squish(c(read_letter(v, "plain", root), read_letter(v, "legal_salience", root)))
  }) |> rlang::set_names(unique(quoted$letter_version))
  found <- purrr::map2_lgl(quoted$letter_version, quoted$wording, \(v, w) {
    all(stringr::str_detect(texts[[v]], stringr::fixed(stringr::str_squish(w))))
  })
  quoted[!found, ]
}
