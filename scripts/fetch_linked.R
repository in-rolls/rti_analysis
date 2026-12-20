# Fetch the public documents that office replies link to instead of attaching ----
## Addresses and pinned checksums are in data/hand/linked_documents.csv. Files go to
## $RTI_RAW/linked_documents/, outside "rti responses", so they are never counted as replies.
## A pinned file that is missing is fetched again; a checksum mismatch stops the run.

raw_root <- path.expand(Sys.getenv("RTI_RAW"))
if (!nzchar(raw_root) || !dir.exists(raw_root)) stop("Set RTI_RAW to the shared Drive rti/ folder.")

linked <- readr::read_csv(here::here("data", "hand", "linked_documents.csv"), col_types = readr::cols(.default = "c"))
problems <- character()
for (i in seq_len(nrow(linked))) {
  row <- linked[i, ]
  dest <- file.path(raw_root, "linked_documents", row$file)
  if (!file.exists(dest)) {
    dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
    ok <- tryCatch(
      {
        curl::curl_download(row$url, dest, handle = curl::new_handle(timeout = 120))
        TRUE
      },
      error = function(e) FALSE
    )
    if (!ok) {
      if (file.exists(dest)) file.remove(dest)
      if (row$status != "not_fetched") problems <- c(problems, paste("Could not fetch", row$file))
      next
    }
  }
  actual <- unname(tools::md5sum(dest))
  if (row$status == "fetched" && actual != row$md5) {
    problems <- c(problems, paste0("Checksum changed: ", row$file, " (pinned ", row$md5, ", now ", actual, ")"))
  }
  if (row$status == "not_fetched") message("Now available, pin it: ", row$file, " md5 ", actual)
}
cat("Linked documents:", nrow(linked), "; problems:", length(problems), "\n")
if (length(problems) > 0) stop(paste(problems, collapse = "\n"))
