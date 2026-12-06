# Build the figure and table catalog from the current KNHANES figures, supplementary workbook
# and the cross-cohort replication figure. Needs ATLAS_SOURCE; figures are converted to PNG previews.
suppressPackageStartupMessages({library(readxl); library(jsonlite)})
args <- commandArgs(FALSE)
script <- sub('^--file=', '', args[grepl('^--file=', args)])
root <- dirname(dirname(normalizePath(script)))
src_root <- Sys.getenv('ATLAS_SOURCE')
stopifnot(nzchar(src_root), dir.exists(src_root))
site <- file.path(root, 'site/research')
for (d in c('figures', 'tables')) {
  unlink(file.path(site, d), recursive=TRUE)
  dir.create(file.path(site, d), recursive=TRUE)
}
sha <- function(path) digest_sha(path)
digest_sha <- function(path) strsplit(system2('shasum', c('-a', '256', shQuote(path)), stdout=TRUE), ' ')[[1]][1]

fig_dir <- file.path(src_root, 'analysis_2/03_图片')
figures <- list(
  list('figure-1','Main figures','Figure 1','Study design and analytical workflow','Figure 1.png'),
  list('figure-2','Main figures','Figure 2','Exposure–phenotype associations across phenotype groups','Figure 2.pdf'),
  list('figure-3','Main figures','Figure 3','Atlas of standardized exposure–phenotype coefficients','Figure 3.pdf'),
  list('figure-4','Main figures','Figure 4','Variance in phenotypes explained by single exposures','Figure 4.pdf'),
  list('figure-5','Main figures','Figure 5','Exposure correlation networks','Figure 5.pdf'),
  list('extended-1','Extended Data figures','Extended Data Figure 1','Atlas construction workflow','Figure Extended 1.pdf'),
  list('extended-2','Extended Data figures','Extended Data Figure 2','Correlations between exposure and phenotype association profiles','Figure Extended 2.pdf'),
  list('extended-3','Extended Data figures','Extended Data Figure 3','Annual recurrence of associations','Figure Extended 3.pdf'),
  list('extended-4','Extended Data figures','Extended Data Figure 4','Age-dependent associations','Figure Extended 4.pdf'),
  list('extended-5','Extended Data figures','Extended Data Figure 5','Vibration of association effects','Figure Extended 5.pdf'),
  list('extended-6','Extended Data figures','Extended Data Figure 6','Sensitivity of coefficients to covariate adjustment','Figure Extended 6.pdf'),
  list('extended-7','Extended Data figures','Extended Data Figure 7','Exposome and polygenic-score increments in explained variance','Figure Extended 7.pdf'),
  list('extended-8','Extended Data figures','Extended Data Figure 8','Association concordance across dietary and biomarker measurements','Figure Extended 8.pdf'),
  list('supplementary-1','Supplementary figures','Supplementary Figure 1','Demographic composition of annual samples','Figure Supplementary 1.pdf'),
  list('supplementary-2','Supplementary figures','Supplementary Figure 2','Distributions of association P values','Figure Supplementary 2.pdf'),
  list('supplementary-3','Supplementary figures','Supplementary Figure 3','Exposure associations and shared profiles for glycated haemoglobin','Figure Supplementary 3.pdf'),
  list('supplementary-4','Supplementary figures','Supplementary Figure 4','Association statistics by exposure category','Figure Supplementary 4.pdf'),
  list('supplementary-5','Supplementary figures','Supplementary Figure 5','Changes in coefficients after full covariate adjustment','Figure Supplementary 5.pdf'),
  list('supplementary-6','Supplementary figures','Supplementary Figure 6','Environmental exposure–phenotype associations','Figure Supplementary 6.pdf'),
  list('cross-cohort-1','Cross-cohort figures','Cross-cohort Figure','Associations replicated across KNHANES, CHARLS and ELSA', NA))
cross <- file.path(src_root, '多队列验证/图片/Figure_多队列重复关联.pdf')
fig_out <- lapply(figures, function(f) {
  src <- if (is.na(f[[5]])) cross else file.path(fig_dir, f[[5]])
  stopifnot(file.exists(src))
  name <- if (is.na(f[[5]])) 'Figure Cross-cohort.pdf' else f[[5]]
  file <- file.path('figures', gsub(' ', '_', name))
  stopifnot(file.copy(src, file.path(site, file)))
  if (grepl('\\.pdf$', name)) {
    stem <- sub('\\.pdf$', '', file.path(site, file))
    stopifnot(system2('pdftoppm', c('-png', '-r', '150', '-singlefile', shQuote(file.path(site, file)), shQuote(stem))) == 0L)
    preview <- paste0(sub('\\.pdf$', '', file), '.png')
  } else preview <- file
  list(id=f[[1]], group=f[[2]], kind='figure', label=f[[3]], title=f[[4]], legend=list(),
    file=file, preview=preview, source_file=name, sha256=sha(file.path(site, file)),
    preview_sha256=sha(file.path(site, preview)))
})

wb_src <- file.path(src_root, 'analysis_2/Supplementary_Tables_KNHANES.xlsx')
wb <- file.path(site, 'tables/Supplementary_Tables_KNHANES.xlsx')
stopifnot(file.copy(wb_src, wb))
titles <- c('Table 1'='Comparison of key results with the reference exposome study',
  'Table S1'='Exposure–phenotype association results', 'Table S2'='Exposure catalogue',
  'Table S3'='Phenotype catalogue', 'Table S4'='Tested coefficients by exposure category',
  'Table S5'='Tested coefficients by phenotype category', 'Table S6'='Additional nutrient biomarker associations',
  'Table S7'='Sensitivity analyses for additional nutrient biomarkers',
  'Table S8'='Air exposures, urinary biomarkers and phenotypes', 'Table S9'='Vibration of effects across adjustment models',
  'Table S10'='External replication and longitudinal follow-up', 'Table S11'='Joint exposure contributions to phenotypic variance',
  'Table S12'='Repeated dietary recalls', 'Table S13'='Sensitivity analyses of selected associations',
  'Table S14'='Exposure information complementarity', 'Table S15'='Exposure associations with health outcomes')
cell <- function(x) {
  if (is.numeric(x)) ifelse(is.na(x), '', ifelse(x == round(x) & abs(x) < 1e15, sprintf('%.0f', x), formatC(x, digits=4, format='g')))
  else ifelse(is.na(x), '', as.character(x))
}
tab_out <- lapply(excel_sheets(wb), function(s) {
  stopifnot(s %in% names(titles))
  d <- suppressMessages(read_excel(wb, s, col_types='guess', guess_max=5000))
  rows <- do.call(cbind, lapply(d, cell))
  if (is.null(dim(rows))) rows <- matrix(rows, nrow=nrow(d))
  id <- if (s == 'Table 1') 'table-1' else tolower(sub('Table ', 'table-', s))
  xlsx <- file.path('tables', paste0(s, '.xlsx')); json <- file.path('tables', paste0(s, '.json'))
  writexl::write_xlsx(setNames(list(d), s), file.path(site, xlsx))
  write_json(list(sections=list(list(title='', columns=names(d), rows=unname(rows)))), file.path(site, json))
  list(id=id, group=if (s == 'Table 1') 'Tables' else 'Supplementary tables', kind='table',
    label=if (s == 'Table 1') 'Table 1' else sub('Table S', 'Supplementary Table ', s), title=unname(titles[s]),
    legend=list(), file=xlsx, source_file=paste0(s, '.xlsx'), sha256=sha(file.path(site, xlsx)),
    data=json, data_sha256=sha(file.path(site, json)), rows=nrow(d), sections=1L)
})
catalog <- list(figures=fig_out, tables=tab_out,
  workbook=list(file='tables/Supplementary_Tables_KNHANES.xlsx', sha256=sha(wb)))
write_json(catalog, file.path(site, 'publications.json'), auto_unbox=TRUE, pretty=TRUE)
cat('Research catalog:', length(fig_out), 'figures,', length(tab_out), 'tables\n')
