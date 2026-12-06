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

# English labels: Chinese<TAB>English dictionaries in scripts/labels, plus a few prefix rules.
load_map <- function(...) {
  l <- unlist(lapply(c(...), function(f) readLines(file.path(root, 'scripts/labels', f), encoding='UTF-8')))
  p <- strsplit(l[nzchar(l)], '\t', fixed=TRUE)
  stopifnot(all(lengths(p) == 2))
  setNames(vapply(p, `[`, '', 2), vapply(p, `[`, '', 1))
}
# Group tables aligning CHARLS and ELSA with the KNHANES Science scheme (written by scripts/regroup.py).
groups_tsv <- function(f) fread(file.path(root, 'scripts/labels', f), encoding='UTF-8', sep='\t')
has_cjk <- function(x) grepl('[　-〿㐀-鿿＀-￯]', x, perl=TRUE)
# CHARLS category labels were stored as GBK bytes read as Latin-1.
demojibake <- function(x) {
  i <- !is.na(x) & grepl('[À-ÿ]', x) & !has_cjk(x)
  if (any(i)) { y <- iconv(iconv(x[i], 'UTF-8', 'latin1'), 'GBK', 'UTF-8'); stopifnot(!anyNA(y)); x[i] <- y }
  x
}
tidy <- function(x) {
  for (r in list(c('；', '; '), c('：', ': '), c('（', ' ('), c('）', ')'), c('，', ', '), c('’', "'"), c('‘', "'"),
    c('“', '"'), c('”', '"'))) x <- gsub(r[1], r[2], x, fixed=TRUE)
  gsub('\\( ', '(', gsub('\\s+', ' ', trimws(x)))
}
translate <- function(x, map, what) {
  u <- unique(x); out <- unname(map[u]); miss <- is.na(out)
  rule <- function(s) {
    s <- sub('^饮食/补充剂：', 'Diet/supplement: ', s); s <- sub('^膳食：', 'Diet: ', s); s <- sub('^近7日BNF', 'Past 7 days: BNF', s)
    s <- gsub('原码(\\d+)，可用字典未提供值标签', 'Code \\1 (no value label)', s)
    parts <- strsplit(s, '；', fixed=TRUE)[[1]]
    parts <- ifelse(parts %in% names(map), map[parts], parts)
    paste(parts, collapse='; ')
  }
  out[miss] <- vapply(u[miss], rule, '')
  out <- tidy(out)
  bad <- u[has_cjk(out)]
  if (length(bad)) stop(what, ': ', length(bad), ' labels without English: ', paste(head(bad, 10), collapse=' | '))
  unname(setNames(out, u)[x])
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
    'bonferroni_p','sig_levels','pair_sig_levels','n','n_years','r2','estimate_alt','profile_id')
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
    significance=sig_levels, pair_significance=pair_sig_levels, n, delta_r2=r2, comparison_model_beta=estimate_alt)]
  fwrite(dl, file.path(dl_dir, paste0(id, '_associations.csv.gz')), compress='gzip')
  cat(sprintf('%s: %d pairs, %d coefficients, %d exposures, %d phenotypes, BY %d, Bonferroni %d; %.1f MB\n',
    info$name, info$pairs, info$coefficients, info$exposures, info$phenotypes, info$pair_BY,
    info$pair_bonferroni, file.info(path)$size / 1e6))
  info
}

infos <- list()

## KNHANES -----------------------------------------------------------------
kr <- P('analysis_2/04_加权线性回归/回归中间文件/03_结果')
pairs <- rd(file.path(kr, '01_配对结果.csv.gz'), select=c('pair_id','exposure_id','phenotype_id','status','n',
  'n_years','transform','delta_r2','p_BY','p_bonferroni'))[status == 'ok']
coef <- rd(file.path(kr, '02_系数结果.csv.gz'), select=c('pair_id','term','level','reference','beta','ci_low',
  'ci_high','p_value','effect_unit','status','p_BY','p_bonferroni'), colClasses=list(character=c('level','reference')))[status == 'ok']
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
tmp <- tempfile(fileext='.xlsx'); stopifnot(file.copy(P('analysis_2/Supplementary_Tables_KNHANES.xlsx'), tmp))
s2 <- as.data.table(read_excel(tmp, 'Table S2')); s3 <- as.data.table(read_excel(tmp, 'Table S3'))
evars <- s2[, .(evarname, evardesc, ecategory=enewsubcategory, esuper=super_ecat_name)]
pvars <- s3[, .(pvarname, pvardesc, pcategory)]
k_internal <- c('Lipids', 'Glucose & insulin', 'Hormones', 'Iron & folate', 'Kidney chemistry')
stopifnot(all(k_internal %in% pvars$pcategory))
pvars[, psuper := fifelse(pcategory %in% k_internal, 'Internal chemical environment', 'Biological exposure and response')]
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
  sig_note='Coefficient significance uses the 81,536-test coefficient family; pair significance uses the 59,217-test pair family.'))

## CHARLS ------------------------------------------------------------------
cq <- rd(P('CHARLS纵向图谱/04_多重检验校正/02_中间文件/02_校正结果.csv.gz'), select=c('pair_id','model','exposure_id',
  'phenotype_id','status','n','by_q','bonferroni_p'))[model == 1 & status == 'ok']
cc <- rd(P('CHARLS纵向图谱/03_正式回归/02_中间文件/04_系数结果.csv.gz'), select=c('pair_id','model','term','level',
  'contrast_label','reference_label','beta','ci_low','ci_high','p'), colClasses=list(character=c('level','contrast_label','reference_label')))
c2 <- cc[model == 2, .(pair_id, term, level, estimate_alt=beta)]
cc <- cc[model == 1]
r2 <- rd(P('CHARLS纵向图谱/05_单暴露及多暴露联合解释方差/02_中间文件/02_单暴露结果.csv.gz'),
  select=c('pair_id','exposure_id','phenotype_id','delta_r2'))
cc <- merge(cc, cq[, .(pair_id, evarname=exposure_id, pvarname=phenotype_id, n, pair_q=by_q, pair_bonferroni_p=bonferroni_p)], by='pair_id')
stopifnot(uniqueN(cc$pair_id) == nrow(cq))
cc <- merge(cc, r2[, .(pair_id, evarname=exposure_id, pvarname=phenotype_id, r2=delta_r2)], by=c('pair_id','evarname','pvarname'), all.x=TRUE)
cc <- merge(cc, c2, by=c('pair_id','term','level'), all.x=TRUE)
xmap <- c('对比类别相对固定参考类别'='Category vs reference', '暴露转换后增加1个固定参照SD'='Per SD of transformed exposure',
  '每增加1个原始等级码'='Per 1-level increase')
cmap <- c(load_map('charls_contrasts.tsv'), xmap)
cc[, contrast_label := translate(demojibake(contrast_label), cmap, 'CHARLS contrasts')]
cc[grepl('^x_', term), reference_label := translate(demojibake(reference_label), cmap, 'CHARLS references')]
cc[, comparison := ifelse(grepl('^x_', term), paste0(contrast_label, ' vs ', reference_label), contrast_label)]
stopifnot(!anyNA(cc$comparison), !any(grepl('[\u00c0-\u00ff]', cc$comparison)))
assoc <- cc[, .(pair_id, evarname, pvarname, comparison, estimate=beta, ci_low, ci_high, p.value=p,
  q=pair_q, bonferroni_p=pair_bonferroni_p, pair_q, pair_bonferroni_p, n, n_years=NA_integer_, r2, estimate_alt)]
lab <- rd(P('CHARLS纵向图谱/04_多重检验校正/02_中间文件/03_主模型全部.csv.gz'),
  select=c('exposure_id','exposure_label','exposure_domain','phenotype_id','phenotype_label','phenotype_domain'))
evars <- unique(lab[, .(evarname=exposure_id, evardesc=exposure_label, ecategory=exposure_domain)], by='evarname')
pvars <- unique(lab[, .(pvarname=phenotype_id, pvardesc=phenotype_label, pcategory=phenotype_domain)], by='pvarname')
evars[, ecategory := to_en(ecategory)]; pvars[, pcategory := to_en(pcategory)]
# Exposure groups follow the Science exposome classification of the frozen CHARLS catalogue
# (domain and subdomain), with the final science review overrides applied.
cl <- P('CHARLS纵向图谱/01_数据清洗/02_中间文件')
sci <- as.data.table(jsonlite::fromJSON(file.path(cl, '06_构念目录.json'))[, c('id','science_top_category','science_subdomain')])
fix <- as.data.table(jsonlite::fromJSON(file.path(cl, '08_科学终核.json'))$changed_science_only)
sci[fix, on='id', `:=`(science_top_category=i.new_top, science_subdomain=i.new_subdomain)]
evars <- evars[evarname %in% assoc$evarname]
stopifnot(!anyDuplicated(sci$id), all(evars$evarname %in% sci$id))
# Subdomains are merged into KNHANES-style groups; working hours move from Lifestyle to Social.
cg <- groups_tsv('charls_exposure_groups.tsv')
sci <- merge(sci[id %in% evars$evarname], cg, by.x='science_subdomain', by.y='subdomain', all.x=TRUE)
stopifnot(!anyNA(sci$group))
evars[sci, on=.(evarname=id), `:=`(ecategory=i.group, esuper=to_science(i.science))]
stopifnot(!anyNA(evars$ecategory), !anyNA(evars$esuper))
# Phenotypes: Science domain (internal chemical environment or biological response) and organ-system group.
pvars <- pvars[pvarname %in% assoc$pvarname]
pg <- groups_tsv('charls_phenotype_groups.tsv')
stopifnot(setequal(pg$id, pvars$pvarname))
pvars[pg, on=.(pvarname=id), `:=`(pcategory=i.group, psuper=to_science(i.science))]
evars[, evardesc := translate(evardesc, load_map('charls_exposures.tsv'), 'CHARLS exposures')]
pvars[, pvardesc := translate(pvardesc, load_map('charls_phenotypes.tsv'), 'CHARLS phenotypes')]
stopifnot(all(assoc$evarname %in% evars$evarname), all(assoc$pvarname %in% pvars$pvarname))
infos$charls <- finish('charls', assoc, evars, pvars, info=list(
  id='charls', name='CHARLS', design='Longitudinal', period='2011–2023',
  model='Unweighted linear regression with community-clustered robust standard errors, adjusted for age, age², sex, hukou, education, per-capita consumption, exposure wave, follow-up time and baseline phenotype',
  comparison_x='Full adjustment without baseline phenotype', comparison_y='Main model (with baseline phenotype)',
  sig_note='Significance uses the overall exposure test of each pair (BY and Bonferroni within the main-model family).'))

## ELSA --------------------------------------------------------------------
eq <- rd(P('ELISA纵向/04_多重检验校正/02_中间文件/M01_校正.csv.gz'), select=c('pair_id','exposure_id','phenotype_id',
  'status','n','by_q','bonferroni_p'))[status == 'ok']
ec <- rd(P('ELISA纵向/03_加权回归/02_中间文件/04_模型结果/M01_系数.csv.gz'), select=c('pair_id','term','level',
  'contrast_label','reference_label','beta','ci_low','ci_high','p','status'),
  colClasses=list(character=c('level','contrast_label','reference_label')))[status == 'ok']
e2 <- rd(P('ELISA纵向/03_加权回归/02_中间文件/04_模型结果/M02_系数.csv.gz'), select=c('pair_id','term','level','beta','status'),
  colClasses=list(character='level'))[status == 'ok']
e2p <- rd(P('ELISA纵向/04_多重检验校正/02_中间文件/M02_校正.csv.gz'), select=c('pair_id','exposure_id','phenotype_id'))
e2 <- merge(e2, e2p, by='pair_id')
ec <- merge(ec, eq[, .(pair_id, evarname=exposure_id, pvarname=phenotype_id, n, pair_q=by_q, pair_bonferroni_p=bonferroni_p)], by='pair_id')
stopifnot(uniqueN(ec$pair_id) == nrow(eq))
ec <- merge(ec, e2[, .(evarname=exposure_id, pvarname=phenotype_id, term, level, estimate_alt=beta)],
  by=c('evarname','pvarname','term','level'), all.x=TRUE)
xmap <- c('每增加一个固定参照分布SD；log变量为变换尺度SD'='Per SD (log scale for log-transformed exposures)',
  '有序项按原编码每增加一级'='Per 1-level increase', '近7日确认使用该类'='Used in past 7 days vs not',
  '近7日确认未使用该类'='Not used in past 7 days vs used')
ec[, comparison := fcase(term %in% c('sin','cos'), paste0('Circular term (', term, ')'),
  grepl('^level', term), paste0(contrast_label, ' vs ', reference_label),
  contrast_label %in% names(xmap), xmap[contrast_label],
  nzchar(reference_label), paste0(contrast_label, ' vs ', reference_label), default=contrast_label)]
er2 <- rd(P('ELISA纵向/05_单暴露及多暴露联合解释方差/02_中间文件/02_单暴露结果.csv.gz'),
  select=c('pair_id','exposure_id','phenotype_id','delta_r2'))
stopifnot(nrow(er2) == nrow(eq), !anyDuplicated(er2$pair_id))
ec <- merge(ec, er2[, .(pair_id, evarname=exposure_id, pvarname=phenotype_id, r2=delta_r2)], by=c('pair_id','evarname','pvarname'), all.x=TRUE)
stopifnot(!anyNA(ec$r2))
assoc <- ec[, .(pair_id, evarname, pvarname, comparison, estimate=beta, ci_low, ci_high, p.value=p,
  q=pair_q, bonferroni_p=pair_bonferroni_p, pair_q, pair_bonferroni_p, n, n_years=NA_integer_, r2, estimate_alt)]
el <- P('ELISA纵向/04_多重检验校正/02_中间文件/10_汇总表')
evars <- rd(file.path(el, '暴露汇总.csv.gz'), select=c('variable_id','label','domain'))[, .(evarname=variable_id, evardesc=label, ecategory=domain)]
pvars <- rd(file.path(el, '表型汇总.csv.gz'), select=c('variable_id','label','domain'))[, .(pvarname=variable_id, pvardesc=label, pcategory=domain)]
# Finer subdomains from the frozen ELSA variable catalogue.
cl <- P('ELISA纵向/01_数据清洗/02_中间文件/09_汇总表')
sub <- rbind(rd(file.path(cl, '最终暴露.csv.gz'), select=c('id','子域')), rd(file.path(cl, '最终表型.csv.gz'), select=c('id','子域')))
setnames(sub, c('id','sub'))
evars[sub, on=.(evarname=id), ecategory := fifelse(nzchar(i.sub), i.sub, ecategory)]
pvars[sub, on=.(pvarname=id), pcategory := fifelse(nzchar(i.sub), i.sub, pcategory)]
evars[, ecategory := to_en(ecategory)]; pvars[, pcategory := to_en(pcategory)]
# Science exposome domain of each exposure from the same catalogue.
sd <- rd(file.path(cl, '最终暴露.csv.gz'), select=c('id','Science分类'))
setnames(sd, c('id','science'))
evars <- evars[evarname %in% assoc$evarname]
stopifnot(all(evars$evarname %in% sd$id))
# Subdomains are merged into KNHANES-style groups. Medications, housing facilities, area context and
# preventive screening take the KNHANES Science domains (Lifestyle, Ecosystems, Ecosystems, Lifestyle).
sg <- merge(rd(file.path(cl, '最终暴露.csv.gz'), select=c('id','子域')), groups_tsv('elsa_exposure_groups.tsv'),
  by.x='子域', by.y='subdomain', all.x=TRUE)[id %in% evars$evarname]
stopifnot(!anyNA(sg$group))
evars[sg, on=.(evarname=id), `:=`(ecategory=i.group, esuper=to_science(i.science))]
stopifnot(!anyNA(evars$esuper), !anyNA(evars$ecategory))
pvars <- pvars[pvarname %in% assoc$pvarname]
pg <- groups_tsv('elsa_phenotype_groups.tsv')
stopifnot(setequal(pg$id, pvars$pvarname))
pvars[pg, on=.(pvarname=id), `:=`(pcategory=i.group, psuper=to_science(i.science))]
# English exposure labels from the catalogue column 变量 (cut at 80 characters in the source).
fe <- rd(file.path(cl, '最终暴露.csv.gz'), select=c('id','变量'))
setnames(fe, c('id','en'))
fe[, en := fifelse(nchar(en) >= 80L, paste0(trimws(en), '…'), en)]
evars[fe, on=.(evarname=id), evardesc := i.en]
evars[, evardesc := translate(evardesc, load_map('elsa_exposures.tsv'), 'ELSA exposures')]
pvars[, pvardesc := translate(pvardesc, load_map('elsa_phenotypes.tsv'), 'ELSA phenotypes')]
stopifnot(!any(has_cjk(assoc$comparison)))
stopifnot(all(assoc$evarname %in% evars$evarname), all(assoc$pvarname %in% pvars$pvarname))
infos$elsa <- finish('elsa', assoc, evars, pvars, info=list(
  id='elsa', name='ELSA', design='Longitudinal', period='Waves 1–11',
  model='Design-weighted linear regression with cluster-robust standard errors, adjusted for age, age², sex, ethnicity, education, wealth, exposure wave, follow-up time and baseline phenotype',
  comparison_x='Full adjustment without baseline phenotype', comparison_y='Main model (with baseline phenotype)',
  sig_note='Significance uses the overall exposure test of each pair (BY and Bonferroni within the main-model family).'))

jsonlite::write_json(unname(infos), file.path(root, 'src/data/cohorts.json'), pretty=TRUE, auto_unbox=TRUE)
cat('Cohort data written.\n')
