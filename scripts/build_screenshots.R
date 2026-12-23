# Redacted screenshots of original pages for ms/received.pdf ----
## Run with `make screenshots`; needs RTI_RAW (the Drive folder). Writes figs/shot_<id>.pdf.
## Each page is rendered to pixels, the boxes in data/hand/screenshots.csv are set to black in the
## pixels themselves, then the page is cropped. Only the cropped pixels are written: nothing under a
## box survives in the output, and no text layer is carried over.

source(here::here("scripts", "00_config.R"))
source(here::here("R", "raw.R"))

raw_root <- Sys.getenv("RTI_RAW")
if (!nzchar(raw_root) || !dir.exists(raw_root)) stop("Set RTI_RAW to the Drive folder.")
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
  if (is.na(x) || x == "") return(list())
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
