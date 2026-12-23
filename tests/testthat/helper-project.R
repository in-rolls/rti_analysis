root <- normalizePath(file.path("..", ".."))
source(file.path(root, "R", "config.R"))
read_analysis <- function() readr::read_csv(file.path(root, "data", "derived", "analysis.csv"), show_col_types = FALSE)

## Run the real stage with disposable outputs. The table writers capture paths where they are defined.
run_stage <- function(script, ...) {
  stage <- list2env(list(...), parent = environment(run_stage))
  out <- withr::local_tempdir()
  stage$paths <- list(derived = out, tables = out, figures = out)
  sys.source(file.path(root, "R", "paper.R"), envir = stage)
  sys.source(file.path(root, "scripts", script), envir = stage)
  stage
}
