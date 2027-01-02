suppressPackageStartupMessages({library(readxl); library(jsonlite)})
args <- commandArgs(FALSE)
script <- sub('^--file=', '', args[grepl('^--file=', args)])
root <- dirname(dirname(normalizePath(script)))
src_root <- Sys.getenv('ATLAS_SOURCE')
stopifnot(nzchar(src_root), dir.exists(src_root))
site <- file.path(root, 'site/research')
catalog <- read_json(file.path(site,'publications.json'))
fig_out <- catalog$figures
sha <- function(path) digest::digest(file=path, algo='sha256')
wb <- file.path(site,'tables/Supplementary_Tables_KNHANES.xlsx')
src <- file.path(src_root,'analysis_2/Supplementary_Tables_KNHANES.xlsx')
titles <- c('KNHANES and the reference study','Association coefficients in the three atlases',
 'Exposure catalogue','Phenotype catalogue','Exposure counts by group','Phenotype counts by group',
 'Joint contributions of broad and narrow exposure sets','Repeated 24-hour dietary recalls',
 'Total cholesterol models','Exposure information complementarity','Ageing measures and memory',
 'Indoor air exposures','Indoor air study phenotypes','Archive · Vibration of effects')
sheets <- c('Table 1',paste0('Table S',1:13))
book <- list()
tab_out <- list()
# Keep each stacked section with its own column names.
blocks <- function(i, col, width) {
  d <- read_excel(src, i, range=cell_limits(c(1,col),c(NA,col+width-1)), col_names=FALSE, col_types='text')
  first <- d[[1]]
  starts <- which(!is.na(first) & is.na(c(NA,head(first,-1))))
  ends <- c(starts[-1]-1,nrow(d))
  sections <- list()
  for(j in seq_along(starts)) {
    r <- starts[j]
    if(grepl('分析目录$',first[r])) next
    h <- r + as.integer(i==10)
    cols <- which(!is.na(d[h,]))
    if(i==7) cols <- intersect(cols, c(1:7,12))
    z <- d[(h+1):ends[j],cols]
    names(z) <- as.character(unlist(d[h,cols]))
    z <- z[!is.na(z[[1]]),]
    z[] <- lapply(z,function(x) {
      value <- suppressWarnings(as.numeric(x))
      if(any(!is.na(x) & !is.finite(value))) x else value
    })
    title <- if(i==7) c('Daily intakes','Intake summary','Effect summary','Daily effects')[j] else first[r]
    sections[[title]] <- z
  }
  sections
}
read_sheet <- function(i) {
  if (i==0) {
    d <- read_excel(file.path(src_root,'analysis_2/Table 1.xlsx'))
    pct <- c(4,8:10,12,14,15,22)
    for(j in 2:3) {
      digits <- if(j==2) c(1,2,2,2,1,2,2,3) else c(1,3,2,3,2,2,2,3)
      d[[j]][pct] <- sprintf('%.*f%%',digits,100*as.numeric(d[[j]][pct]))
    }
    return(list(d))
  }
  if (i==1) {
    a <- lapply(c('knhanes','charls','elsa'),function(id)
      data.table::fread(file.path(site,'data',paste0(id,'_associations.csv.gz')),
        select=c('cohort','exposure_id','phenotype_id','outcome','contrast','n','beta','ci_low','ci_high','p','BY_q','bonferroni_p','delta_r2','pair_p','pair_BY_q','pair_bonferroni_p')))
    return(list(data.table::rbindlist(a)))
  }
  if(i==7) return(blocks(7,1,12))
  if(i==10) return(c(blocks(10,1,10),blocks(10,63,10),blocks(10,139,10)))
  if (i %in% 8:9) {
    blocks <- switch(as.character(i),'8'=list(1:11),'9'=list(KNHANES=1:8,CHARLS=25:34,ELSA=43:52))
    return(lapply(blocks,function(cols) {
      d <- read_excel(src,i,range=cell_limits(c(2,min(cols)),c(NA,max(cols))), guess_max=60000)
      if (i==8) names(d)[4:11] <- paste(rep(c('Single','k','k−1','k+1'),each=2),rep(c('β','P_BY'),4))
      d[!is.na(d[[1]]),]
    }))
  }
  d <- read_excel(src,i,guess_max=65000)
  if(i %in% c(2,3,6)) d <- d[d[[1]] %in% c('KNHANES','CHARLS','ELSA'),]
  if(i %in% 4:5) d <- d[,!grepl('骨科',names(d))]
  list(d)
}
for(i in 0:13) {
  s <- sheets[i+1]
  xlsx <- paste0('tables/',s,'.xlsx')
  json <- paste0('tables/',s,'.json')
  if(i==13) {
    # The existing VoE release stays archived until the new analysis is available.
    tab <- catalog$tables[[i+1]]
    stopifnot(tab$sha256==sha(file.path(site,xlsx)),tab$data_sha256==sha(file.path(site,json)))
    tab$title <- titles[i+1]
    tab_out[[i+1]] <- tab
    book[[s]] <- read_excel(file.path(site,xlsx),guess_max=65000)
    next
  }
  parts <- suppressMessages(read_sheet(i))
  labels <- names(parts)
  names(parts) <- if(length(parts)==1) s else if(i==10)
    paste(s,sub(' .*','',labels),seq_along(parts)) else paste(s,labels)
  book <- c(book,parts)
  writexl::write_xlsx(parts,file.path(site,xlsx),format_headers=FALSE)
  sections <- lapply(names(parts),function(nm) {
    d <- parts[[nm]]
    rows <- do.call(cbind,lapply(d,function(x) ifelse(is.na(x),'',as.character(if(is.numeric(x)) signif(x,6) else x))))
    list(title=unbox(if(i==10) labels[match(nm,names(parts))] else if(length(parts)>1) nm else ''),columns=names(d),rows=unname(rows))
  })
  write_json(list(sections=sections),file.path(site,json))
  tab_out[[i+1]] <- list(id=tolower(sub(' ','-',s)),group=if(i==0) 'Tables' else 'Supplementary tables',
    kind='table',label=sub('Table S','Supplementary Table ',s),title=titles[i+1],file=xlsx,source_file=basename(xlsx),
    sha256=sha(file.path(site,xlsx)),data=json,data_sha256=sha(file.path(site,json)),
    rows=sum(vapply(parts,nrow,integer(1))),sections=length(parts),legend=list())
  cat(s,tab_out[[i+1]]$rows,'\n')
}
writexl::write_xlsx(book,wb,format_headers=FALSE)
catalog <- list(figures=fig_out,tables=tab_out,workbook=list(file='tables/Supplementary_Tables_KNHANES.xlsx',sha256=sha(wb)))
write_json(catalog,file.path(site,'publications.json'),auto_unbox=TRUE,pretty=TRUE)
