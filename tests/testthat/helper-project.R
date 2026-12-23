root <- normalizePath(file.path("..", ".."))
source(file.path(root, "scripts", "00_config.R"))
read_analysis <- function() readRDS(file.path(root, "data", "derived", "analysis.rds"))

## Run the real stage with disposable outputs. The table writers capture paths where they are defined.
run_stage <- function(script, ...) {
  stage <- list2env(list(...), parent = environment(run_stage))
  out <- withr::local_tempdir()
  stage$paths <- list(derived = out, tables = out, figures = out)
  sys.source(file.path(root, "R", "paper.R"), envir = stage)
  sys.source(file.path(root, "scripts", script), envir = stage)
  stage
}
