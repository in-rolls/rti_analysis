# Read the CIC quarterly return forms that offices linked to ----
## Text-layer forms are parsed here; scanned forms are read by hand in data/hand/cic_returns_read.csv.
## Block I, "Requests" row: opening balance, received by transfer under s.6(3), received in the quarter,
## transferred out, rejected, replied. Needs the files from `make fetch-linked`.

raw_root <- path.expand(Sys.getenv("RTI_RAW"))
if (!nzchar(raw_root) || !dir.exists(raw_root)) stop("Set RTI_RAW to the shared Drive rti/ folder.")

linked <- readr::read_csv(here::here("data", "hand", "linked_documents.csv"), col_types = readr::cols(.default = "c"))
by_hand <- readr::read_csv(here::here("data", "hand", "cic_returns_read.csv"), col_types = readr::cols(.default = "c"))
measures <- c("opening", "received_transfer", "received", "transferred", "rejected", "replied")

read_form <- function(file) {
  text <- paste(pdftools::pdf_text(file.path(raw_root, "linked_documents", file)), collapse = "\n")
  quarter <- stringr::str_match(text, "Quarter : (\\w+) Quarter \\([^)]*\\)\\s*(\\d{4})-(\\d{4})")
  requests <- stringr::str_match(text, "\\n\\s*Requests((?:\\s+\\d+){6})")
  if (any(is.na(quarter)) || is.na(requests[1, 2])) return(NULL)
  values <- as.integer(strsplit(stringr::str_trim(requests[1, 2]), "\\s+")[[1]])
  tibble::tibble(
    file = file, page = "1", fy = paste0(quarter[1, 3], "-", substr(quarter[1, 4], 3, 4)),
    quarter = as.character(match(quarter[1, 2], c("Ist", "2nd", "3rd", "4th"))),
    !!!stats::setNames(as.list(as.character(values)), measures),
    read_by = "scripts/read_cic_returns.R", note = "text layer"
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
