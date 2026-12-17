source("scripts/00_config.R")


raw_root <- path.expand(Sys.getenv("RTI_RAW"))
if (!nzchar(raw_root) || !dir.exists(raw_root)) stop("Set RTI_RAW to the shared Drive rti/ folder.")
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
