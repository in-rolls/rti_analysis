source("scripts/00_config.R")

raw_root <- path.expand(Sys.getenv("RTI_RAW"))
if (!nzchar(raw_root) || !dir.exists(raw_root)) stop("Set RTI_RAW to the shared Drive rti/ folder.")
manifest <- readr::read_csv(here::here("data", "raw_manifest.csv"), show_col_types = FALSE)

documents <- find_pinned_originals(raw_root, "RTI Status", manifest) |>
  match_documents("RTI Status", read_assignments()$app_id) |>
  dplyr::mutate(page = portable_name(basename(path)))

page_results <- purrr::map(file.path(raw_root, documents$path), read_status_document)
status_pages <- documents |>
  dplyr::transmute(app_id, page) |>
  dplyr::mutate(
    status = purrr::map_chr(page_results, "status"),
    action_date = do.call(c, purrr::map(page_results, "action_date")),
    remark = purrr::map_chr(page_results, "remark"),
    read_by = purrr::map_chr(page_results, "read_by")
  )

## Pages the reader cannot classify are read by eye and recorded in data/hand/status_page_reads.csv
manual_readings <- readr::read_csv(here::here("data", "hand", "status_page_reads.csv"),
  col_types = readr::cols(action_date = "D", .default = "c"), show_col_types = FALSE
)
status_pages <- status_pages |>
  dplyr::rows_update(
    manual_readings |> dplyr::transmute(page, status, action_date, read_by = "by eye"),
    by = "page", unmatched = "error"
  ) |>
  dplyr::arrange(app_id, page)

unread_pages <- status_pages |> dplyr::filter(status == "unread")
if (nrow(unread_pages) > 0) stop("Status pages to read by eye: ", paste(unread_pages$page, collapse = ", "))
readr::write_csv(status_pages, here::here("data", "derived", "status_pages.csv"), na = "")
print(dplyr::count(status_pages, status, read_by))
