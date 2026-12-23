source("R/config.R")
set.seed(seed)

run_stage <- function(script) {
  message("Running ", script)
  stage <- new.env(parent = globalenv())
  sys.source(file.path("scripts", script), envir = stage)
  invisible(stage)
}

rti <- run_stage("03_prepare_data.R")$rti
coding <- run_stage("04_check_coding.R")
if (identical(commandArgs(trailingOnly = TRUE), "--item-review")) {
  coding$build_item_review(raw_directory())
  quit(status = 0)
}

joined <- coding$joined
filed <- dplyr::filter(rti, filed == 1L)
eligible <- dplyr::filter(rti, past30 == 1L)

run_stage("05_filings.R")
by_state <- run_stage("06_responses.R")$response_by_state
run_stage("07_content.R")
effects <- run_stage("08_effects.R")$main_effects
run_stage("09_refusals.R")
run_stage("10_received.R")
run_stage("11_caseload.R")
run_stage("12_write_results.R")
