# Cohort results are kept outside the startup bundle and read once per cohort.
.cohort_cache <- new.env(parent=emptyenv())
load_cohort <- function(id, version='') {
  if (!is.null(.cohort_cache[[id]])) return(.cohort_cache[[id]])
  local_site <- Sys.getenv('KNHANES_LOCAL_SITE')
  if (nzchar(local_site)) {
    d <- readRDS(file.path(local_site, 'data/cohorts', paste0(id, '.rds')))
  } else {
    base <- shiny::getDefaultReactiveDomain()$input$atlas_site_url
    shiny::req(!is.null(base), nzchar(base))
    path <- tempfile(fileext='.rds')
    on.exit(unlink(path), add=TRUE)
    utils::download.file(paste0(base, 'data/cohorts/', id, '.rds?v=', version), path, mode='wb', quiet=TRUE)
    d <- readRDS(path)
  }
  a <- d$assoc
  e <- match(a$evarname, d$evars$evarname)
  p <- match(a$pvarname, d$pvars$pvarname)
  a$evardesc <- d$evars$evardesc[e]
  a$ecategory <- d$evars$ecategory[e]
  a$pvardesc <- d$pvars$pvardesc[p]
  a$pcategory <- d$pvars$pcategory[p]
  d$assoc <- a
  d$groups <- sort(unique(d$evars$ecategory))
  .cohort_cache[[id]] <- d
  d
}
