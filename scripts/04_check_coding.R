# Check the item codes before analysis ----
tabs_items <- read_item_tables()
manifest <- readr::read_csv(here::here("data", "raw_manifest.csv"), col_types = "cccc")
problems <- validate_items(tabs_items, rti, manifest)
if (length(problems) > 0) stop("Item tables fail their checks:\n  ", paste(problems, collapse = "\n  "))

## Join the summary to the application file, refusing a join that changes the row count
join_items <- function(applications, summary) {
  if (anyDuplicated(summary$app_id)) stop("Item summary has an application twice")
  out <- dplyr::left_join(applications, summary, by = "app_id")
  if (nrow(out) != nrow(applications)) stop("Joining the item summary changed the application count")
  out
}

summary_items <- summarize_items(tabs_items)
joined <- join_items(rti, summary_items)

# Private packet for checking the codes against the original pages ----
build_item_review <- function(raw_root) {
  ## Where each linked file is on this machine, found by its manifest key
  folders <- unique(manifest$folder[manifest$path_md5 %in% tabs_items$links$path_md5])
  on_disk <- purrr::map_dfr(folders, \(f) list_originals(raw_root, f))
  links <- tabs_items$links |>
    dplyr::left_join(dplyr::select(on_disk, path_md5, path), by = "path_md5")
  if (anyNA(links$path)) {
    stop("Linked files not found under RTI_RAW: ", paste(links$md5[is.na(links$path)], collapse = ", "))
  }
  ## A file inside a pinned archive is extracted once, by member name, and checked against its own checksum
  member_dir <- file.path(here::here("data", "private", "item_review"), "members")
  extract_member <- function(md5, archive) {
    m <- tabs_items$members[tabs_items$members$md5 == md5, ][1, ]
    out <- file.path(member_dir, paste0(md5, ".", tools::file_ext(m$member)))
    if (!file.exists(out)) {
      dir.create(member_dir, recursive = TRUE, showWarnings = FALSE)
      writeBin(unzip_member(archive, m$member), out)
    }
    stopifnot(unname(tools::md5sum(out)) == md5)
    out
  }
  unzip_member <- function(archive, member) {
    con <- unz(archive, member, open = "rb")
    on.exit(close(con))
    readBin(con, "raw", n = 1e9)
  }
  links <- links |>
    dplyr::mutate(full = file.path(raw_root, path), name = basename(path)) |>
    dplyr::mutate(
      is_member = md5 %in% tabs_items$members$md5,
      member = tabs_items$members$member[match(md5, tabs_items$members$md5)],
      name = dplyr::if_else(is_member, paste0(name, " : ", member), name),
      full = purrr::map2_chr(md5, full, \(m, f) if (m %in% tabs_items$members$md5) extract_member(m, f) else f)
    ) |>
    dplyr::group_by(app_id) |>
    dplyr::mutate(file_no = match(md5, unique(md5))) |>
    dplyr::ungroup()

  files <- unique(links[c("full", "md5")])
  if (!identical(unname(tools::md5sum(files$full)), files$md5)) stop("Review files differ from their pins.")

  out_dir <- here::here("data", "private", "item_review")
  img_dir <- file.path(out_dir, "pages")
  dir.create(img_dir, recursive = TRUE, showWarnings = FALSE)

  ## One JPEG per cited page, scaled to a readable width and embedded, so the HTML is a single file
  page_image <- function(md5, page) {
    ## validate_items() already refuses other forms; checked again because both reach the shell
    stopifnot(grepl("^[0-9a-f]{32}$", md5), grepl("^[0-9]+$", page))
    page <- as.character(as.integer(page))
    src <- links$full[match(md5, links$md5)]
    if (grepl("\\.jsonl$", src)) {
      return("<p><em>Cited from an email body in the pinned mail batch; there is no page to draw.</em></p>")
    }
    jpg <- file.path(img_dir, sprintf("%s_p%s.jpg", md5, page))
    if (!file.exists(jpg)) {
      stem <- sub("\\.jpg$", "", jpg)
      if (grepl("\\.pdf$", tolower(src))) {
        system2("pdftoppm", c(
          "-jpeg", "-jpegopt", "quality=70", "-scale-to", "1400", "-singlefile",
          "-f", shQuote(page), "-l", shQuote(page),
          shQuote(src), shQuote(stem)
        ))
      } else {
        system2("sips", c("-Z", "1400", "-s", "format", "jpeg", shQuote(src), "--out", shQuote(jpg)), stdout = FALSE)
      }
    }
    if (!file.exists(jpg)) {
      stop("Cannot draw page ", page, " of ", md5)
    }
    sprintf(
      '<img src="data:image/jpeg;base64,%s" style="max-width:100%%;border:1px solid #ccc">',
      jsonlite::base64_enc(readBin(jpg, "raw", file.size(jpg)))
    )
  }

  esc <- function(x) {
    x <- dplyr::coalesce(as.character(x), "")
    x <- gsub("&", "&amp;", x, fixed = TRUE)
    x <- gsub("<", "&lt;", x, fixed = TRUE)
    gsub(">", "&gt;", x, fixed = TRUE)
  }
  cell <- \(x) paste0("<td>", esc(x), "</td>")

  apps <- unique(tabs_items$items$app_id)
  sections <- purrr::map_chr(apps, \(app) {
    s <- summary_items[summary_items$app_id == app, ]
    old <- rti$disposition[rti$app_id == app]
    head <- sprintf(
      "<h2 id='%s'>%s</h2><p>%s. Letter %s. Item rule: <b>%s</b>; strict: <b>%s</b>; earlier code: <b>%s</b>.</p>",
      app, app, esc(rti$office_name[rti$app_id == app]), esc(rti$template_version[rti$app_id == app]),
      s$disposition_items, s$disposition_strict, dplyr::coalesce(old, "not coded")
    )
    rp <- tabs_items$replies[tabs_items$replies$app_id == app, ]
    replies <- paste0(
      "<table><tr><th>Reply</th><th>Office</th><th>Role</th><th>Date</th><th>Medium</th>",
      "<th>Enclosures claimed / found</th><th>Note</th></tr>",
      paste0("<tr>", cell(rp$reply_id), cell(rp$office), cell(rp$office_role), cell(rp$reply_date),
        cell(rp$medium), cell(paste(rp$enclosures_claimed, "/", rp$enclosures_found)), cell(rp$note), "</tr>",
        collapse = ""
      ),
      "</table>"
    )
    ln <- links[links$app_id == app, ]
    files <- paste0(
      "<p>Files: ", paste(sprintf("%d = %s (%s)", ln$file_no, esc(ln$name), ln$role), collapse = "; "), "</p>"
    )
    it <- tabs_items$items[tabs_items$items$app_id == app, ] |>
      dplyr::mutate(file = ln$file_no[match(source_md5, ln$md5)])
    rows <- paste0(
      "<tr", ifelse(it$status %in% c("silent", "not_asked", "fallback_used"), " class='quiet'", ""), ">",
      cell(it$reply_id), cell(it$element), cell(it$status),
      cell(paste(dplyr::coalesce(it$form, ""), dplyr::coalesce(it$coverage, ""))),
      cell(paste(dplyr::coalesce(it$period_start, ""), dplyr::coalesce(it$period_end, ""))),
      cell(it$usable), cell(it$value), cell(it$return_year), cell(it$office_text_en), cell(it$provision),
      cell(ifelse(is.na(it$file), "", sprintf("file %s p. %s", it$file, it$page))),
      cell(it$second_agree), cell(it$checked_by), cell(it$note), "</tr>",
      collapse = ""
    )
    items <- paste0(
      "<table><tr><th>Reply</th><th>Element</th><th>Status</th><th>Form, coverage</th><th>Period</th>",
      "<th>Usable</th><th>Value</th><th>Return year</th><th>Office's words (English)</th><th>Provision</th>",
      "<th>Source</th><th>Passes agree</th><th>Checked by</th><th>Note</th></tr>", rows, "</table>"
    )
    cited <- it |>
      dplyr::filter(!is.na(source_md5), !is.na(page)) |>
      dplyr::distinct(source_md5, page, file) |>
      dplyr::arrange(file, as.integer(page))
    pages <- purrr::pmap_chr(cited, \(source_md5, page, file) {
      sprintf("<h4>File %s, page %s</h4>%s", file, page, page_image(source_md5, page))
    })
    paste(head, replies, files, items, paste(pages, collapse = "\n"), sep = "\n")
  })

  style <- paste(
    "body{font-family:sans-serif;max-width:1200px;margin:auto;font-size:13px}",
    "table{border-collapse:collapse;margin:8px 0}td,th{border:1px solid #bbb;padding:3px 5px;vertical-align:top}",
    "tr.quiet{color:#888}h2{border-top:2px solid #333;padding-top:12px}"
  )
  toc <- paste0("<p>", paste(sprintf("<a href='#%s'>%s</a>", apps, apps), collapse = " · "), "</p>")
  html <- c(
    "<!DOCTYPE html><html><head><meta charset='utf-8'><title>Item coding review</title>",
    "<style>", style, "</style></head><body>",
    "<h1>Item-level reply coding: all replies in this freeze</h1>",
    sprintf(
      paste0(
        "<p>Data date %s. Rows are model-coded unless 'Checked by' names a person. Gray rows say the reply ",
        "had nothing for that element. Each cited page is drawn below its table from the pinned original.</p>"
      ),
      format(as_of)
    ),
    toc, sections, "</body></html>"
  )
  out <- file.path(out_dir, "item_review.html")
  writeLines(html, out, useBytes = TRUE)
  message("Wrote ", out, " (", length(apps), " applications)")
}
