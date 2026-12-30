# Convert the formal atlas results of KNHANES, CHARLS and ELSA into browser data files.
# No model is refitted. Run with ATLAS_SOURCE set to the folder that holds the three atlases.
suppressPackageStartupMessages({library(data.table); library(readxl)})
args <- commandArgs(FALSE)
script <- sub('^--file=', '', args[grepl('^--file=', args)])
root <- dirname(dirname(normalizePath(script)))
src_root <- Sys.getenv('ATLAS_SOURCE')
stopifnot(nzchar(src_root), dir.exists(src_root))
out_dir <- file.path(root, 'site/data/cohorts')
dl_dir <- file.path(root, 'site/research/data')
dir.create(out_dir, recursive=TRUE, showWarnings=FALSE)
dir.create(dl_dir, recursive=TRUE, showWarnings=FALSE)
P <- function(...) file.path(src_root, ...)
source(file.path(root, 'scripts/categories.R'))
rd <- function(path, ...) fread(path, encoding='UTF-8', ...)

catalogues <- function(id, screen, assoc) {
  labels <- function(role) rd(file.path(root,'scripts/labels',paste0(id,role,'.tsv')))
  e <- labels('e')
  p <- labels('p')
  stopifnot(setequal(e$evarname,assoc$evarname), setequal(p$pvarname,assoc$pvarname))
  e[screen[变量名 %in% e$evarname], on=.(evarname=变量名), `:=`(ecategory=to_group(i.二级分组),esuper=to_science(i.一级分类))]
  p[screen[变量名 %in% p$pvarname], on=.(pvarname=变量名), `:=`(pcategory=to_group(i.二级分组),psuper=to_science(i.一级分类))]
  list(e=e,p=p)
}
# Regression screening workbook: variables kept for the atlas, with their Science domain and group.
screen_vars <- function(path) {
  x <- as.data.table(read_excel(path, '01_回归变量', col_types='text'))[回归范围 == 'M1 有结果']
  stopifnot(!anyDuplicated(x$变量名))
  x
}
has_cjk <- function(x) grepl('[　-〿㐀-鿿＀-￯]', x, perl=TRUE)
contrast <- function(x) {
  x <- sub('^(是：符合|明确选择：).*','Yes',x)
  x <- sub('^(否：未符合|有效作答中未选择：).*','No',x)
  labels <- rd(file.path(root,'scripts/labels/charls_contrasts.tsv'),header=FALSE)
  map <- c(setNames(labels$V2,labels$V1),xmap)
  ifelse(x %in% names(map),map[x],x)
}

sig_label <- function(q, bonf) {
  factor(ifelse(!is.na(bonf) & bonf < 0.05, 'Bonf.<0.05', ifelse(!is.na(q) & q < 0.05, 'BY<0.05', '> BY & Bonf.')),
    levels=c('> BY & Bonf.', 'BY<0.05', 'Bonf.<0.05'))
}

# Pearson similarity of association profiles; coefficients with P >= 0.10 or missing set to zero.
similarity <- function(ids, cols, beta, p, top=25L, min_shared=20L) {
  ri <- match(ids, unique(ids)); ci <- match(cols, unique(cols))
  M <- matrix(0, length(unique(ids)), length(unique(cols)))
  O <- matrix(0, nrow(M), ncol(M))
  M[cbind(ri, ci)] <- ifelse(p < 0.10, beta, 0)
  O[cbind(ri, ci)] <- 1
  rownames(M) <- unique(ids)
  res <- vector('list', nrow(M))
  step <- 500L
  for (s in seq(1L, nrow(M), by=step)) {
    rows <- s:min(nrow(M), s + step - 1L)
    R <- suppressWarnings(cor(t(M[rows, , drop=FALSE]), t(M)))
    S <- O[rows, , drop=FALSE] %*% t(O)
    for (k in seq_along(rows)) {
      i <- rows[k]
      ok <- which(S[k, ] >= min_shared & seq_len(nrow(M)) != i & is.finite(R[k, ]))
      if (!length(ok)) next
      ok <- ok[order(-R[k, ok])][seq_len(min(top, length(ok)))]
      res[[i]] <- data.table(x=rownames(M)[i], y=rownames(M)[ok], r=R[k, ok], n_shared=as.integer(S[k, ok]))
    }
  }
  rbindlist(res)
}

finish <- function(id, assoc, evars, pvars, info, edges=NULL, nodes=NULL) {
  assoc[, sig_levels := sig_label(q, bonferroni_p)]
  if (!'outcome' %in% names(assoc)) assoc[, outcome := 'quant']
  assoc[, pair_sig_levels := sig_label(pair_q, pair_bonferroni_p)]
  assoc[, profile_id := paste(evarname, comparison, sep=' :: ')]
  setorder(assoc, pvarname, evarname, comparison)
  # Similar phenotypes: profiles across exposure contrasts.
  psim <- similarity(assoc$pvarname, assoc$profile_id, assoc$estimate, assoc$p.value)
  # Similar exposures: contrast profiles across phenotypes.
  esim <- similarity(assoc$profile_id, assoc$pvarname, assoc$estimate, assoc$p.value, top=20L)
  profiles <- unique(assoc[, .(profile_id, evarname, comparison)])
  evars <- evars[evarname %in% assoc$evarname]
  pvars <- pvars[pvarname %in% assoc$pvarname]
  stopifnot(nrow(assoc)==keys[db==info$name,.N], !anyNA(assoc$estimate), !anyNA(assoc$comparison))
  pvars[unique(assoc[,.(pvarname,outcome)]),on='pvarname',pvardesc := paste0(pvardesc, fcase(i.outcome=='binary',' (binary)',i.outcome=='ordinal',' (ordinal)',default=''))]
  stopifnot(!any(has_cjk(c(evars$evardesc, pvars$pvardesc, evars$ecategory, pvars$pcategory, assoc$comparison))))
  evars[, evardesc_selector := paste0(evardesc, ' (', evarname, ')')]
  pvars[, pvardesc_selector := paste0(pvardesc, ' (', pvarname, ')')]
  setorder(evars, ecategory, evardesc); setorder(pvars, pcategory, pvardesc)
  pairs <- unique(assoc[, .(pair_id, pair_sig_levels)])
  info$pairs <- nrow(pairs)
  info$coefficients <- nrow(assoc)
  info$exposures <- uniqueN(assoc$evarname)
  info$phenotypes <- uniqueN(assoc$pvarname)
  info$pair_BY <- sum(pairs$pair_sig_levels != '> BY & Bonf.')
  info$pair_bonferroni <- sum(pairs$pair_sig_levels == 'Bonf.<0.05')
  info$has_r2 <- any(!is.na(assoc$r2))
  info$has_globe <- !is.null(edges)
  keep <- c('pair_id','evarname','pvarname','comparison','estimate','ci_low','ci_high','p.value','q',
    'bonferroni_p','sig_levels','pair_sig_levels','n','n_years','outcome','r2','estimate_alt','profile_id')
  assoc <- assoc[, ..keep]
  for (v in c('evarname','pvarname','comparison','profile_id')) assoc[, (v) := as.character(get(v))]
  data <- list(info=info, assoc=as.data.frame(assoc), evars=as.data.frame(evars), pvars=as.data.frame(pvars),
    psim=as.data.frame(psim), esim=as.data.frame(esim), profiles=as.data.frame(profiles),
    edges=if (is.null(edges)) NULL else as.data.frame(edges), nodes=if (is.null(nodes)) NULL else as.data.frame(nodes))
  path <- file.path(out_dir, paste0(id, '.rds'))
  saveRDS(data, path, compress='gzip', version=3)
  stopifnot(identical(readRDS(path)$assoc, data$assoc))
  info$version <- substr(unname(tools::md5sum(path)), 1, 16)
  # Full download table.
  dl <- merge(assoc, evars[, .(evarname, exposure=evardesc, exposure_category=ecategory)], by='evarname')
  dl <- merge(dl, pvars[, .(pvarname, phenotype=pvardesc, phenotype_category=pcategory)], by='pvarname')
  dl <- dl[, .(cohort=info$name, exposure_id=evarname, exposure, exposure_category, phenotype_id=pvarname, phenotype,
    phenotype_category, contrast=comparison, beta=estimate, ci_low, ci_high, p=p.value, BY_q=q, bonferroni_p,
    significance=sig_levels, pair_significance=pair_sig_levels, n, outcome, delta_r2=r2, comparison_model_beta=estimate_alt)]
  fwrite(dl, file.path(dl_dir, paste0(id, '_associations.csv.gz')), compress='gzip')
  cat(sprintf('%s: %d pairs, %d coefficients, %d exposures, %d phenotypes, BY %d, Bonferroni %d; %.1f MB\n',
    info$name, info$pairs, info$coefficients, info$exposures, info$phenotypes, info$pair_BY,
    info$pair_bonferroni, file.info(path)$size / 1e6))
  info
}

infos <- list()
wb <- P('analysis_2/Supplementary_Tables_KNHANES.xlsx')
keys <- as.data.table(read_excel(wb,1,col_types=c(rep('text',4),rep('skip',length(names(read_excel(wb,1,n_max=0)))-4))))
setnames(keys,c('db','term','exposure_id','phenotype_id'))
reported <- function(x, cohort) {
  k <- keys[db==cohort]
  y <- merge(x,unique(k[,.(exposure_id,phenotype_id)]),by=c('exposure_id','phenotype_id'))
  stopifnot(nrow(y)==uniqueN(k,by=c('exposure_id','phenotype_id')), !anyDuplicated(y$pair_id))
  y
}

## KNHANES -----------------------------------------------------------------
kr <- P('analysis_2/04_加权线性回归/回归中间文件/03_结果')
pairs <- rd(file.path(kr, '01_配对结果.csv.gz'), select=c('pair_id','exposure_id','phenotype_id','status','n',
  'n_years','transform','delta_r2','family_n','p_BY','p_bonferroni'))[status == 'ok']
coef <- rd(file.path(kr, '02_系数结果.csv.gz'), select=c('pair_id','term','level','reference','beta','ci_low',
  'ci_high','p_value','effect_unit','status','family_n','p_BY','p_bonferroni'), colClasses=list(character=c('level','reference')))[status == 'ok']
alt <- rd(P('analysis_2/04_加权线性回归/回归中间文件/12_其他模型/04_结果/M2/02_系数结果.csv.gz'),
  select=c('pair_id','term','level','beta','status'), colClasses=list(character='level'))[status == 'ok']
coef <- merge(coef, pairs[, .(pair_id, evarname=exposure_id, pvarname=phenotype_id, n, n_years, transform,
  r2=delta_r2, pair_q=p_BY, pair_bonferroni_p=p_bonferroni)], by='pair_id')
coef <- merge(coef, alt[, .(pair_id, term, level, estimate_alt=beta)], by=c('pair_id','term','level'), all.x=TRUE)
coef[, comparison := fcase(
  effect_unit == '表型SD/该类别相对参照组', paste0('Level ', level, ' vs ', reference),
  effect_unit == '表型SD/升高1等级', 'Per 1-level increase',
  effect_unit == '表型SD/圆周基函数1单位', paste0('Circular term (', term, ')'),
  transform == 'log10_shift', 'Per SD of log10 exposure',
  default='Per SD of exposure')]
stopifnot(!anyNA(coef$comparison))
assoc <- coef[, .(pair_id, evarname, pvarname, comparison, estimate=beta, ci_low, ci_high, p.value=p_value,
  q=p_BY, bonferroni_p=p_bonferroni, pair_q, pair_bonferroni_p, n, n_years, r2, estimate_alt)]
evars <- rd(file.path(root,'scripts/labels/kr_evars.tsv'))
pvars <- rd(file.path(root,'scripts/labels/kr_pvars.tsv'))
stopifnot(all(assoc$evarname %in% evars$evarname), all(assoc$pvarname %in% pvars$pvarname))
cor_all <- as.data.table(readRDS(P('analysis_2/05_暴露相关性分析/相关中间文件/05_全局结果.rds'))$correlations)
edges <- cor_all[status == 'ok' & abs(r) > 0.25 & p_bonferroni < 0.05,
  .(xvarname=node_x, yvarname=node_y, variable_x, variable_y, estimate=r, p_bonferroni)]
nodes <- as.data.table(readRDS(P('analysis_2/05_暴露相关性分析/相关中间文件/05_全局结果.rds'))$nodes)[
  node_id %in% c(edges$xvarname, edges$yvarname), .(node_id, variable_id, label)]
nodes <- merge(nodes, evars[, .(variable_id=evarname, category=ecategory)], by='variable_id', all.x=TRUE)
setcolorder(nodes, 'node_id')
infos$knhanes <- finish('knhanes', assoc, evars, pvars, edges=edges, nodes=nodes, info=list(
  id='knhanes', name='KNHANES', design='Cross-sectional', period='2007–2024',
  model='Survey-weighted linear regression adjusted for age, age², sex, household income, education and survey year',
  comparison_x='Base model (no covariates)', comparison_y='Main model',
  sig_note=sprintf('Coefficient significance uses the %s-test coefficient family; pair significance uses the %s-test pair family.',
    format(unique(coef$family_n), big.mark=','), format(unique(pairs$family_n), big.mark=','))))

## CHARLS ------------------------------------------------------------------
cq <- rd(P('CHARLS纵向图谱/04_多重检验校正/02_中间文件/02_校正结果.csv.gz'), select=c('pair_id','model','exposure_id',
  'phenotype_id','status','n','outcome','delta_r2','by_q','bonferroni_p'))[model == 1 & status == 'ok']
cs <- screen_vars(P('CHARLS纵向图谱/02_回归筛选.xlsx'))
cq <- reported(cq,'CHARLS')
cc <- rd(P('CHARLS纵向图谱/03_正式回归/02_中间文件/16_全部系数.csv.gz'), select=c('pair_id','model','term','level',
  'contrast_label','reference_label','beta','ci_low','ci_high','p'), colClasses=list(character=c('level','contrast_label','reference_label')))
c2 <- cc[model == 2, .(pair_id, term, level, estimate_alt=beta)]
cc <- cc[model == 1]
cc <- merge(cc, cq[, .(pair_id, evarname=exposure_id, pvarname=phenotype_id, n, outcome, r2=delta_r2, pair_q=by_q, pair_bonferroni_p=bonferroni_p)], by='pair_id')
stopifnot(uniqueN(cc$pair_id) == nrow(cq))
cc <- merge(cc, c2, by=c('pair_id','term','level'), all.x=TRUE)
xmap <- c('对比类别相对固定参考类别'='Category vs reference', '暴露转换后增加1个固定参照SD'='Per SD of transformed exposure',
  '每增加1个原始等级码'='Per 1-level increase')
cc[, contrast_label := contrast(contrast_label)]
cc[grepl('^x_', term), reference_label := contrast(reference_label)]
cc[, comparison := ifelse(grepl('^x_', term), paste0(contrast_label, ' vs ', reference_label), contrast_label)]
stopifnot(!anyNA(cc$comparison), !any(grepl('[\u00c0-\u00ff]', cc$comparison)))
assoc <- cc[, .(pair_id, evarname, pvarname, comparison, estimate=beta, ci_low, ci_high, p.value=p,
  q=pair_q, bonferroni_p=pair_bonferroni_p, pair_q, pair_bonferroni_p, n, n_years=NA_integer_, outcome, r2, estimate_alt)]
vars <- catalogues('charls', cs, assoc)
evars <- vars$e
pvars <- vars$p
infos$charls <- finish('charls', assoc, evars, pvars, info=list(
  id='charls', name='CHARLS', design='Longitudinal', period='2011–2023',
  model='Unweighted regression with community-clustered robust standard errors, adjusted for age, age², sex, hukou, education, per-capita consumption, exposure wave, follow-up time and baseline phenotype',
  comparison_x='Full adjustment without baseline phenotype', comparison_y='Main model (with baseline phenotype)',
  sig_note='Significance uses the overall exposure test of each pair (BY and Bonferroni within the main-model family).'))

## ELSA --------------------------------------------------------------------
eq <- rd(P('ELISA纵向/04_多重检验校正/02_中间文件/M01_校正.csv.gz'), select=c('pair_id','exposure_id','phenotype_id',
  'status','n','outcome','delta_r2','by_q','bonferroni_p'))[status == 'ok']
eq <- reported(eq,'ELSA')
ec <- rd(P('ELISA纵向/04_多重检验校正/02_中间文件/M01_主图谱系数.csv.gz'), select=c('pair_id','term','level','reference',
  'contrast_label','reference_label','beta','ci_low','ci_high','p','status'),
  colClasses=list(character=c('level','reference','contrast_label','reference_label')))[status == 'ok']
e2 <- rd(P('ELISA纵向/03_加权回归/02_中间文件/10_筛选结果/M02_系数.csv.gz'), select=c('exposure_id','phenotype_id','term','level','reference','beta','status'),
  colClasses=list(character=c('level','reference')))[status == 'ok']
ec <- merge(ec, eq[, .(pair_id, evarname=exposure_id, pvarname=phenotype_id, n, outcome, r2=delta_r2, pair_q=by_q, pair_bonferroni_p=bonferroni_p)], by='pair_id')
stopifnot(uniqueN(ec$pair_id) == nrow(eq))
ec <- merge(ec, e2[, .(evarname=exposure_id, pvarname=phenotype_id, term, level, reference, estimate_alt=beta)],
  by=c('evarname','pvarname','term','level','reference'), all.x=TRUE)
xmap <- c('每 1 SD'='Per SD','对数转换后每 1 SD'='Per SD after log transformation','每升高一级'='Per level',
  '社区评价每升高1分（1最积极，7最消极）'='Per point (1 most positive to 7 most negative)',
  '年龄每增加 1 SD'='Per SD of age','每碗原报告量，log10(x+0.25) 后每1 SD'='Per SD of log10(amount per bowl + 0.25)',
  '分'='Points','当年英镑（存量或一次性金额）'='GBP (stock or lump sum)','周/年'='Weeks per year','原始类别编码'='Original category code',
  '小时/日'='Hours per day','计数（对象见题干）'='Count','岁'='Years of age','周'='Weeks','人'='Persons','日或夜（按题干）'='Days or nights',
  '年'='Years','当年英镑/人/年'='GBP per person per year','当年英镑/年'='GBP per year','杯或份'='Glasses or servings',
  '小时'='Hours','小时/周'='Hours per week','品脱'='Pints','每增加一个固定参照分布SD；log变量为变换尺度SD'='Per SD (log scale for log-transformed exposures)',
  '有序项按原编码每增加一级'='Per 1-level increase', '近7日确认使用该类'='Used in past 7 days vs not',
  '近7日确认未使用该类'='Not used in past 7 days vs used')
ec[, comparison := fcase(term %in% c('sin','cos'), paste0('Circular term (', term, ')'),
  grepl('^level', term), paste0(contrast_label, ' vs ', reference_label),
  contrast_label %in% names(xmap), xmap[contrast_label],
  nzchar(reference_label), paste0(contrast_label, ' vs ', reference_label), default=contrast_label)]
assoc <- ec[, .(pair_id, evarname, pvarname, comparison, estimate=beta, ci_low, ci_high, p.value=p,
  q=pair_q, bonferroni_p=pair_bonferroni_p, pair_q, pair_bonferroni_p, n, n_years=NA_integer_, outcome, r2, estimate_alt)]
es <- screen_vars(P('ELISA纵向/01_回归筛选.xlsx'))
vars <- catalogues('elsa', es, assoc)
evars <- vars$e
pvars <- vars$p
infos$elsa <- finish('elsa', assoc, evars, pvars, info=list(
  id='elsa', name='ELSA', design='Longitudinal', period='Waves 1–11',
  model='Design-weighted regression with cluster-robust standard errors, adjusted for age, age², sex, ethnicity, education, wealth, exposure wave, follow-up time and baseline phenotype',
  comparison_x='Full adjustment without baseline phenotype', comparison_y='Main model (with baseline phenotype)',
  sig_note='Significance uses the overall exposure test of each pair (BY and Bonferroni within the main-model family).'))

jsonlite::write_json(unname(infos), file.path(root, 'src/data/cohorts.json'), pretty=TRUE, auto_unbox=TRUE)
cat('Cohort data written.\n')
