source("scripts/00_config.R")

stages <- c("parse_emails", "read_sheets", "match_events", "read_status_pages", "build_status")
for (stage in stages) {
  message("Running ", stage)
  sys.source(file.path("scripts", paste0(stage, ".R")), envir = new.env(parent = globalenv()))
}
write_build_stamp(here::here(), raw_freeze, as_of)
message("Wrote ", stamp_path)
