# Group → variable lists of each atlas for the homepage variable map.
# Reads the built cohort files, so it needs no access to the source atlases.
root <- normalizePath(file.path(dirname(sub('^--file=', '', grep('^--file=', commandArgs(FALSE), value=TRUE))), '..'))
cohorts <- jsonlite::fromJSON(file.path(root, 'src/data/cohorts.json'))
groups <- function(id, label, group, super=NULL) {
  d <- data.frame(id=id, label=label, group=group, super=if (is.null(super)) '' else super)
  # A group name can sit in two Science domains (ELSA blood & inflammation); each domain gets its own entry.
  d <- d[order(d$group, d$super, d$label), ]
  key <- paste(d$super, d$group)
  lapply(split(d, factor(key, levels=unique(key))), function(g)
    list(name=g$group[1], super=g$super[1], vars=unname(Map(c, g$id, g$label))))
}
out <- lapply(seq_len(nrow(cohorts)), function(i) {
  x <- readRDS(file.path(root, 'site/data/cohorts', paste0(cohorts$id[i], '.rds')))
  e <- x$evars; p <- x$pvars
  stopifnot(nrow(e) == cohorts$exposures[i], nrow(p) == cohorts$phenotypes[i],
    !anyNA(e$ecategory), !anyNA(p$pcategory), !anyNA(e$esuper), !anyNA(p$psuper), !anyDuplicated(e$evarname), !anyDuplicated(p$pvarname))
  list(id=cohorts$id[i], name=cohorts$name[i],
    exposures=unname(groups(e$evarname, e$evardesc, e$ecategory, e$esuper)),
    phenotypes=unname(groups(p$pvarname, p$pvardesc, p$pcategory, p$psuper)))
})
path <- file.path(root, 'site/data/variable_map.json')
jsonlite::write_json(list(cohorts=out), path, auto_unbox=TRUE)
chk <- jsonlite::fromJSON(path, simplifyVector=FALSE)$cohorts
for (k in seq_along(chk)) {
  n <- function(gs) sum(vapply(gs, function(g) length(g$vars), 1L))
  stopifnot(n(chk[[k]]$exposures) == cohorts$exposures[k], n(chk[[k]]$phenotypes) == cohorts$phenotypes[k])
  cat(sprintf('%s: %d exposures in %d groups; %d phenotypes in %d groups\n', chk[[k]]$name,
    n(chk[[k]]$exposures), length(chk[[k]]$exposures), n(chk[[k]]$phenotypes), length(chk[[k]]$phenotypes)))
}
cat(sprintf('Variable map: %.0f KB\n', file.info(path)$size / 1024))
# Version tag for cache busting; the app and homepage read it at build time.
writeLines(substr(unname(tools::md5sum(path)), 1, 16), file.path(root, 'src/data/variable_map_version.txt'))
