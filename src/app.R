# Exposome–Phenome Atlas browser for KNHANES, CHARLS and ELSA
# Adapted from the PE Browser App by Chirag Patel (Posit Shiny, 12/30/24)

library(dplyr)
library(tidyr)
library(forcats)
library(ggplot2)
library(stringr)
library(DT)
library(cowplot)
library(shiny)
library(reactable)
library(igraph)
library(ggridges)

source("R/style.R", local=TRUE)
source("R/browser.R", local=TRUE)

cohorts <- jsonlite::fromJSON("data/cohorts.json")
cohort_choices <- setNames(cohorts$id, paste0(cohorts$name, " (", cohorts$design, ")"))
figure_files <- jsonlite::fromJSON("data/figures.json")
table_files <- jsonlite::fromJSON("data/tables.json")
release <- jsonlite::fromJSON("data/publication_versions.json")
research_page <- paste0("research/index.html?v=", release$catalog)
fmt <- function(x) format(x, big.mark=",", scientific=FALSE, trim=TRUE)
# Interactive plot output: hover cards, click to open, optional drag-to-zoom.
iplot <- function(id, height="auto", zoom=FALSE) {
  plotOutput(id, height=height,
    hover=hoverOpts(paste0(id, "_hover"), delay=80, delayType="debounce", nullOutside=TRUE),
    click=paste0(id, "_click"),
    brush=if (zoom) brushOpts(paste0(id, "_brush"), resetOnNew=TRUE, fill="#2F7EB5", stroke="#2F7EB5", opacity=.12) else NULL,
    dblclick=if (zoom) paste0(id, "_dblclick") else NULL)
}
plot_hint <- function(zoom=TRUE) p(class="plot-hint", icon("hand-pointer"),
  if (zoom) " Hover a point for details, click it to open, drag to zoom and double-click to reset." else " Hover a point for details and click it to open.")
map_version <- readLines("data/variable_map_version.txt", warn=FALSE)[1]

cohort_table <- tags$table(class="cohort-summary",
  tags$thead(tags$tr(lapply(c("Cohort","Design","Period","Exposures","Phenotypes","Pairs","Coefficients","BY q < 0.05 pairs","Bonferroni pairs"), tags$th))),
  tags$tbody(lapply(seq_len(nrow(cohorts)), function(i) with(cohorts[i,], tags$tr(
    tags$td(name), tags$td(design), tags$td(period), tags$td(fmt(exposures)), tags$td(fmt(phenotypes)),
    tags$td(fmt(pairs)), tags$td(fmt(coefficients)), tags$td(fmt(pair_BY)), tags$td(fmt(pair_bonferroni)))))))

## ui
ui <- navbarPage("Exposome–Phenome Atlas", id = "main_nav",
    header = div(class="cohort-bar", selectInput("cohort", "Cohort", choices=cohort_choices, selected="knhanes", width="280px")),
    tabPanel("About",
      mainPanel(width=12,
        h1("The Exposome–Phenome Atlases of KNHANES, CHARLS and ELSA"),
        div(class="variable-map", `data-src`=paste0("data/variable_map.json?v=", map_version),
          p("Variable groups of each atlas are listed in the E and P catalogs.")),
        h2("Overview"),
        p("This site presents three exposure–phenotype association atlases: a cross-sectional atlas of participants in the Korean national survey (KNHANES) and two longitudinal atlases of middle-aged and older adults in China (CHARLS) and England (ELSA). Each atlas tests eligible exposure–phenotype pairs in a single-exposure model and corrects for multiple testing with the Benjamini–Yekutieli (BY) and Bonferroni procedures."),
        cohort_table,
        h2("Using the atlas"),
        p("Choose a cohort at the top of the page, then browse by phenotype, exposure or exposure group. Search the selectors, switch plot tabs, sort and search the summary tables, or download the results. Counts in the overview and sidebars refer to exposure–phenotype pairs. Each regression coefficient has its own P value and adjusted significance. A categorical exposure can contribute several coefficients to one pair."),
        h2("Analysis definitions"),
        tags$ul(lapply(seq_len(nrow(cohorts)), function(i) tags$li(tags$b(cohorts$name[i]), ": ", cohorts$model[i], ". ", cohorts$sig_note[i]))),
        p("Coefficients are in standard deviations for quantitative phenotypes and log odds for binary and ordinal phenotypes. In the longitudinal atlases each participant contributes the earliest eligible exposure measurement and the next valid phenotype measurement. Model comparison plots show the comparison model on the x axis and the main model on the y axis. In CHARLS, indoor walking difficulty was measured at follow-up only and is excluded from the baseline comparison. ΔR² denotes the increment beyond covariates in R² for quantitative outcomes and pseudo-R² for binary or ordinal outcomes."),
        p("Exposures and phenotypes of all three atlases are grouped by the exposome domains of Vermeulen et al. (Science 2020). The variable map and browser use the groups in Supplementary Tables 2 and 3."),
        h2("Data and software"),
        p(a("ZJR analysis software", href="https://github.com/zjy666223/ZJR")),
        p(a("Data and figure downloads", href="#", onclick="$('a[data-value=\"Downloads\"]').tab('show');return false;"))
      )
    ),
    tabPanel("Browse By Phenotype",
        sidebarPanel(width=3,
            selectInput("pvarname", h3("By Phenotype"), choices=NULL),
            actionButton("copy_pheno_link", "Copy Link to This Phenotype", icon = icon("link")),
            uiOutput("pheno_stats")
        ),
        mainPanel(width=9,
            h1(textOutput("pvariable_description")),
            h2("Category:", textOutput("pvariable_subcategory", inline=TRUE)),
            tabsetPanel(type = "tabs",
                tabPanel("-log(P) vs. Exposure Group", plot_hint(FALSE), iplot("by_phenotype_manhattan_plot"),
                         p(class="plot-note", "Each row is an exposure group, ordered by its strongest association; each point is one exposure coefficient.")),
                tabPanel("Effect Sizes", plotOutput("by_phenotype_effect_size", height="auto"), p(class="plot-note", "Absolute coefficients by exposure group.")),
                tabPanel("R^2", plotOutput("by_phenotype_r2_plot", height="420px")),
                tabPanel("-log(P) vs. Effect Size", plot_hint(), iplot("by_phenotype_volcano_plot", "480px", zoom=TRUE),
                         p(class="plot-note", "Shaded background: all coefficients of the same phenotype category.")),
                tabPanel("Globe", plotOutput("by_phenotype_globe_plot", height="560px"),
                        p(class="plot-note", "Nodes are measurements of exposures with Bonferroni-significant pair tests for the selected phenotype. Edges show exposure correlations with |r| > 0.25 and Bonferroni P < 0.05; up to 100 strongest edges are displayed. Available for KNHANES."),
                        h3("Globe Abbreviation Legend"),
                         DTOutput("by_phenotype_globe_legend_table")),
                tabPanel("Model comparison", plot_hint(), iplot("by_phenotype_estimate_plot", "480px", zoom=TRUE))
            ),
            h3("Summary Statistics"),
            reactableOutput("by_phenotype_table"),
            downloadButton("by_phenotype_table_download", "Download Summary Statistics"),
            h3("Similar Phenotypes"), p("Pearson correlation across at least 20 shared exposure contrasts. Coefficients with P ≥ 0.10 are set to zero. Missing estimates are excluded."),
            reactableOutput("exposure_corr_table")
        )
    ),

    tabPanel("Browse By Exposure",
             sidebarPanel(width=3,
                 selectizeInput("evarname", h3("By Exposure"), choices=NULL, options=list(placeholder="Search exposures…")),
                 actionButton("copy_expo_link", "Copy Link to This Exposure", icon = icon("link")),
                 uiOutput("expo_stats")
             ),
             mainPanel(width=9,
               h1(textOutput("evariable_description")),
               h2("Category:", textOutput("evariable_subcategory", inline=TRUE)),
               tabsetPanel(type = "tabs",
                           tabPanel("-log(P) vs. Effect Size", plot_hint(), iplot("by_exposure_volcano_plot", "480px", zoom=TRUE),
                                    p(class="plot-note", "Shaded background: all coefficients of the same exposure group.")),
                           tabPanel("-log(P) vs. Phenotype Group", plot_hint(FALSE), iplot("by_exposure_strip_plot")),
                           tabPanel("ES Histogram", plotOutput("by_exposure_context_plot", height="auto"), p(class="plot-note", "Coefficients with BY q < 0.05.")),
                           tabPanel("R^2", plotOutput("by_exposure_r2_plot", height="420px")),
                           tabPanel("Model comparison", plot_hint(), iplot("by_exposure_estimate_plot", "480px", zoom=TRUE))
               ),
               h3("Summary Statistics"),
               reactableOutput("by_exposure_table"),
               downloadButton("by_exposure_table_download", "Download Summary Statistics"),
               h3("Similar Exposures"), p("Pearson correlation across at least 20 shared phenotypes for each exposure contrast. Coefficients with P ≥ 0.10 are set to zero. Missing estimates are excluded."),
               reactableOutput("phenotype_corr_table")
             )
    ),

    tabPanel("Browse by Exposure Group",
               sidebarPanel(width=3,
               selectInput("egroup", h3("By Group"), choices=NULL),
               actionButton("copy_group_link", "Copy Link to This Group", icon = icon("link")),
               uiOutput("group_stats")
             ),
             mainPanel(width=9,
               h1(textOutput("egroup_description")),
               tabsetPanel(type="tabs",
                           tabPanel("-log(P) vs. Effect Size", plot_hint(), iplot("by_exposure_group_volcano_plot", "480px", zoom=TRUE)),
                           tabPanel("-log(P) vs. Phenotype Group", plot_hint(FALSE), iplot("by_exposure_group_strip_plot")),
                           tabPanel("ES Histogram", plotOutput("by_exposure_group_context_plot", height="auto")),
                           tabPanel("R^2", plotOutput("by_exposure_group_r2_plot", height="420px")),
                           tabPanel("Model comparison", plot_hint(), iplot("by_exposure_group_estimate_plot", "480px", zoom=TRUE))
                ),
               h3("Summary Statistics for each E"),
               reactableOutput("by_exposure_group_table"),
               downloadButton("by_exposure_group_table_download", "Download Summary Statistics")
             )
    ),
  tabPanel("E Catalog",
    mainPanel(
      h1("Exposome Catalog"),
      reactableOutput("e_catalog_table")
    )
  ),
  tabPanel("P Catalog",
           mainPanel(
             h1("Phenome Catalog"),
             reactableOutput("p_catalog_table")
           )
  ),
  tabPanel("Downloads", mainPanel(
    h1("Results, figures and tables"),
    h3("Summary results"),
    tags$ul(lapply(seq_len(nrow(cohorts)), function(i)
      tags$li(a(paste(cohorts$name[i], "associations (CSV, gzip)"), href=paste0("research/data/", cohorts$id[i], "_associations.csv.gz?v=",cohorts$version[i]), download=NA)))),
    p(a("Browse all figures and tables", href=research_page, target="_blank")),
    h3("Figures"),
    selectInput("figure", "Select a figure", choices=setNames(seq_len(nrow(figure_files)),figure_files$title)),
    uiOutput("figure_preview"),
    h3("Three-cohort tables"),
    p(a("Download atlas workbook", href=paste0("research/tables/Supplementary_Tables_KNHANES.xlsx?v=",release$workbook), download="Supplementary_Tables_KNHANES.xlsx")),
    selectInput("publication_table", "Select a table", choices=setNames(seq_len(nrow(table_files)), paste(table_files$label, table_files$title, sep=" · "))),
    uiOutput("publication_table_preview")
  ))
)

ui <- tagList(tags$head(includeCSS("www/study.css")), includeScript("www/browser.js"), includeScript("www/variable-map.js"), ui)

### table and figure functions

PCAP <- 20
lp <- function(p) -log10(pmax(p, 10^-PCAP))
fmt_p <- function(x) ifelse(is.na(x), "–", ifelse(x == 0, "< 1e-300", formatC(x, format="e", digits=2)))
short <- function(x, n=34) ifelse(nchar(x) > n, paste0(substr(x, 1, n - 1), "…"), x)
esc <- htmltools::htmlEscape

# Hover card for one coefficient; `title` is the clicked item, `sub` the other side of the pair.
tip_html <- function(rows, title, sub, action) {
  r2 <- ifelse(is.na(rows$r2), "", paste0("<tr><td>ΔR²</td><td>", sprintf("%.3f%%", 100 * rows$r2), "</td></tr>"))
  paste0("<div class='tt-title'>", esc(title), "</div><div class='tt-sub'>", esc(sub), "</div>",
    "<div class='tt-contrast'>", esc(rows$comparison), "</div><table>",
    "<tr><td>β (95% CI)</td><td>", sprintf("%.3f (%.3f, %.3f)", rows$estimate, rows$ci_low, rows$ci_high), "</td></tr>",
    "<tr><td>P</td><td>", fmt_p(rows$p.value), "</td></tr><tr><td>Coefficient BY q</td><td>", fmt_p(rows$q), "</td></tr>",
    "<tr><td>Pair BY q</td><td>", fmt_p(rows$pair_q), "</td></tr>", r2,
    "<tr><td>N</td><td>", format(rows$n, big.mark=","), "</td></tr></table>",
    "<div class='tt-sig sig-", as.integer(rows$sig_levels), "'>", unname(sig_labels[as.character(rows$sig_levels)]), "</div>",
    "<div class='tt-action'>", action, "</div>")
}

# Adds the hover text and click target used by every interactive scatter plot.
with_tips <- function(rows, target) {
  if (target == "exposure") {
    rows$tip <- tip_html(rows, rows$evardesc, rows$pvardesc, "Click to open this exposure")
    rows$target <- rows$evarname
  } else {
    rows$tip <- tip_html(rows, rows$pvardesc, rows$evardesc, "Click to open this phenotype")
    rows$target <- rows$pvarname
  }
  rows$target_type <- target
  rows
}

# Strip chart: one row per group, one point per coefficient; avoids overlapping axis labels.
strip_data <- function(rows, group, has_r2, target) {
  validate(need(nrow(rows) > 0, "No associations for this selection."))
  rows$group <- rows[[group]]
  ord <- rows |> group_by(group) |> summarize(score=max(lp(p.value)), .groups="drop") |> arrange(score) |> mutate(gi=row_number())
  rows <- rows |> left_join(ord |> select(group, gi), by="group") |> arrange(evarname, pvarname, comparison)
  rows$y <- rows$gi + (((seq_len(nrow(rows)) * 0.618034) %% 1) - .5) * .64
  rows <- with_tips(rows, target)
  long <- rows |> mutate(metric="−log10 P (capped at 20)", x=lp(p.value))
  if (has_r2) long <- bind_rows(long, rows |> mutate(metric="ΔR² (%)", x=100 * r2))
  long$metric <- factor(long$metric, levels=c("−log10 P (capped at 20)", "ΔR² (%)"))
  long <- long |> filter(!is.na(x)) |> arrange(sig_levels)
  attr(long, "groups") <- ord
  long
}

plot_strip <- function(long) {
  ord <- attr(long, "groups")
  bands <- ord |> filter(gi %% 2 == 0)
  ggplot(long, aes(x, y)) +
    geom_rect(data=bands, aes(xmin=-Inf, xmax=Inf, ymin=gi - .5, ymax=gi + .5), fill=study_colors[["band"]], inherit.aes=FALSE) +
    geom_point(aes(color=sig_levels, size=sig_levels, alpha=sig_levels), stroke=0, show.legend=TRUE) +
    study_sig_color() + study_sig_size() + study_sig_alpha() +
    scale_y_continuous(breaks=ord$gi, labels=short(ord$group, 46), expand=expansion(add=.55)) +
    scale_x_continuous(expand=expansion(mult=c(.02, .05))) +
    facet_grid(. ~ metric, scales="free_x") + labs(x=NULL, y=NULL) + study_theme() +
    theme(panel.grid.major.y=element_blank(), axis.text.y=element_text(size=11.5, color=study_colors[["ink"]]))
}
strip_height <- function(n_groups) max(360, 110 + 26 * n_groups)

plot_adjusted_r2_cdf <- function(to_plot) {
  to_plot <- to_plot |> filter(!is.na(r2_adjusted_vs_base)) |> mutate(r2=pmax(r2_adjusted_vs_base, 1e-5))
  validate(need(nrow(to_plot) > 0, "No ΔR² values for this selection."))
  ggplot(to_plot, aes(r2, color=sig_levels)) + stat_ecdf(linewidth=1.15, pad=FALSE, show.legend=TRUE) +
    scale_x_log10(breaks=10^(-5:-1), labels=c("≤0.001%", "0.01%", "0.1%", "1%", "10%")) +
    scale_y_continuous(labels=scales::label_percent()) +
    scale_color_manual(values=sig_colors, breaks=names(sig_colors), labels=unname(sig_labels), drop=FALSE) +
    study_theme() + xlab("Increment in R² or pseudo-R² (log scale)") + ylab("Cumulative share of pairs")
}

volcano_data <- function(rows, target) {
  validate(need(nrow(rows) > 0, "No associations for this selection."))
  with_tips(rows, target) |> mutate(x=estimate, y=lp(p.value)) |> arrange(sig_levels)
}

plot_volcano <- function(pts, bg=NULL, zoom=NULL, label_col="evardesc") {
  p <- ggplot(pts, aes(x, y))
  if (!is.null(bg) && !is.null(zoom)) bg <- bg |> filter(between(estimate, zoom$x[1], zoom$x[2]), between(lp(p.value), zoom$y[1], zoom$y[2]))
  if (!is.null(bg) && nrow(bg)) p <- p + geom_bin_2d(data=bg |> mutate(x=estimate, y=lp(p.value)), aes(x, y), bins=70, inherit.aes=FALSE) +
    scale_fill_gradient(low="#F1F4F7", high="#A9B5C1", trans="log10", guide="none")
  top <- pts |> filter(sig_levels == "Bonf.<0.05") |> arrange(p.value) |> distinct(.data[[label_col]], .keep_all=TRUE) |> head(6)
  p <- p + geom_vline(xintercept=0, color="#9AA6B2", linewidth=.4, linetype="dashed") +
    geom_point(aes(color=sig_levels, size=sig_levels, alpha=sig_levels), stroke=0, show.legend=TRUE) +
    study_sig_color() + study_sig_size() + study_sig_alpha()
  if (nrow(top)) p <- p + geom_text(data=top, aes(label=short(.data[[label_col]], 28)), size=3.4, vjust=-.9,
    color=study_colors[["ink"]], check_overlap=TRUE)
  if (!is.null(zoom)) p <- p + coord_cartesian(xlim=zoom$x, ylim=zoom$y)
  p + study_theme() + xlab("Coefficient β per contrast") + ylab("−log10 P (capped at 20)")
}

estimate_data <- function(rows, target) {
  rows <- rows |> filter(!is.na(estimate_alt), pvarname != "p_function_indoor_walk")
  validate(need(nrow(rows) > 0, "No model comparison available for this selection."))
  with_tips(rows, target) |> mutate(x=estimate_alt, y=estimate) |> arrange(sig_levels)
}

plot_estimates <- function(pts, info, zoom=NULL) {
  r <- suppressWarnings(cor(pts$x, pts$y))
  p <- ggplot(pts, aes(x, y)) +
    geom_hline(yintercept=0, color="#D5DCE3", linewidth=.4) + geom_vline(xintercept=0, color="#D5DCE3", linewidth=.4) +
    geom_abline(linetype="dashed", color="#8794A1", linewidth=.5) +
    geom_point(aes(color=sig_levels, size=sig_levels, alpha=sig_levels), stroke=0, show.legend=TRUE) +
    study_sig_color() + study_sig_size() + study_sig_alpha() +
    annotate("text", x=-Inf, y=Inf, hjust=-.08, vjust=1.6, label=sprintf("r = %.3f · %s coefficients", r, format(nrow(pts), big.mark=",")),
      size=4, color=study_colors[["ink"]], fontface="bold")
  if (!is.null(zoom)) p <- p + coord_cartesian(xlim=zoom$x, ylim=zoom$y)
  p + xlab(paste0(info$comparison_x, " β")) + ylab(paste0(info$comparison_y, " β")) + study_theme()
}

reactable_tibble <- function(meta_obj) {
  meta_obj |> transmute(p_description=pvardesc, e_description=evardesc, comparison,
    effect.size=estimate, ci_low, ci_high, r.squared=r2,
    p.value, BY=q, Bonferroni=bonferroni_p, sig_levels=as.character(sig_levels),
    total_sample_size=n, n_years, exposure_id=evarname, phenotype_id=pvarname, pair_id, pair_p, pair_BY_q=pair_q, pair_bonferroni_p)
}

sig_badge <- function(value) {
  cls <- unname(c("> BY & Bonf."="ns", "BY<0.05"="by", "Bonf.<0.05"="bonf")[value])
  htmltools::span(class=paste("sig-badge", cls), unname(sig_labels[value]))
}

reactable_summary_stats <- function(meta_obj) {
  display <- reactable_tibble(meta_obj)
  has_r2 <- any(!is.na(display$r.squared))
  reactable(display, defaultSorted=if (has_r2) list(r.squared="desc") else list(p.value="asc"), searchable=TRUE,
    defaultPageSize=10, showPageSizeOptions=TRUE, pageSizeOptions=c(10,25,50), highlight=TRUE, striped=TRUE,
    compact=TRUE, defaultColDef=colDef(minWidth=85), columns=list(
      p_description=colDef(name="Phenotype",minWidth=145),
      e_description=colDef(name="Exposure",minWidth=170),
      comparison=colDef(name="Contrast",minWidth=125),
      effect.size=colDef(name="β",format=colFormat(digits=3), style=function(v) list(color=if (v > 0) study_colors[["red"]] else study_colors[["blue"]], fontWeight=600)),
      ci_low=colDef(name="95% CI low",format=colFormat(digits=3)),
      ci_high=colDef(name="95% CI high",format=colFormat(digits=3)),
      r.squared=colDef(name="ΔR²",format=colFormat(percent=TRUE, digits=3),show=has_r2),
      p.value=colDef(name="P",cell=function(v) format(v,digits=3,scientific=TRUE)),
      BY=colDef(name="BY q",cell=function(v) format(v,digits=3,scientific=TRUE)),
      Bonferroni=colDef(show=FALSE),sig_levels=colDef(name="Significance",minWidth=150, cell=sig_badge),
      total_sample_size=colDef(name="N",format=colFormat(separators=TRUE)),
      n_years=colDef(name="Years",show=any(!is.na(display$n_years))),
      exposure_id=colDef(show=FALSE),phenotype_id=colDef(show=FALSE),pair_id=colDef(show=FALSE),
      pair_p=colDef(show=FALSE),pair_BY_q=colDef(show=FALSE),pair_bonferroni_p=colDef(show=FALSE)))
}

plot_effect_size_box <- function(to_plot) {
  validate(need(nrow(to_plot) > 0, "No associations for this selection."))
  to_plot <- to_plot |> mutate(ecategory=fct_reorder(factor(short(ecategory, 46)), abs(estimate), .fun=median))
  ggplot(to_plot, aes(y=ecategory, x=abs(estimate), fill=sig_levels, color=sig_levels)) +
    geom_boxplot(outlier.size=.8, outlier.alpha=.5, alpha=.35, linewidth=.45, width=.72,
      position=position_dodge2(preserve="single")) +
    ylab(NULL) + xlab("Absolute coefficient |β|") +
    study_sig_fill() + study_sig_color() + guides(color="none") + study_theme() +
    theme(panel.grid.major.y=element_blank(), axis.text.y=element_text(size=11.5, color=study_colors[["ink"]]))
}

plot_context <- function(to_plot, focus) {
  validate(need(any(to_plot$cat_subcat == focus), "No coefficients with BY q < 0.05 for this selection."))
  to_plot <- to_plot |> mutate(col=ifelse(cat_subcat == focus, 'red', 'black'),
    cat_subcat=fct_rev(fct_relevel(factor(cat_subcat), focus, after = 0)))
  levels(to_plot$cat_subcat) <- short(levels(to_plot$cat_subcat), 46)
  ggplot(to_plot, aes(y=cat_subcat, x=estimate, fill=col)) +
    geom_vline(xintercept=0, color="#9AA6B2", linewidth=.4, linetype="dashed") +
    geom_density_ridges(scale=1.8, alpha=.9, color="white", linewidth=.35, rel_min_height=.005) +
    study_theme() + ylab(NULL) + xlab("Coefficient β (BY q < 0.05)") + study_context_fill() +
    theme(legend.position="none", panel.grid.major.y=element_blank(), axis.text.y=element_text(size=11.5, color=study_colors[["ink"]]))
}

globe_data <- function(d, ids) {
  edges <- d$edges |> filter(variable_x %in% ids, variable_y %in% ids) |> arrange(desc(abs(estimate))) |> head(100)
  nodes <- d$nodes |> filter(node_id %in% c(edges$xvarname, edges$yvarname)) |> mutate(abbr=sprintf("E%02d",row_number()))
  list(edges=edges, nodes=nodes)
}

exposome_globe_plot <- function(gd) {
  validate(need(nrow(gd$edges)>0,"No exposure correlations meet the selected thresholds."))
  g <- graph_from_data_frame(gd$edges |> select(xvarname,yvarname,estimate), directed=FALSE,
    vertices=gd$nodes |> select(node_id,everything()))
  cats <- sort(unique(V(g)$category))
  pal <- setNames(grDevices::hcl.colors(max(length(cats), 2), "Set 2")[seq_along(cats)], cats)
  E(g)$color <- grDevices::adjustcolor(ifelse(E(g)$estimate>0, study_colors[["red"]], study_colors[["blue"]]), alpha.f=.55)
  par(mar=c(0,0,0,0), family="sans")
  plot(g, layout=layout_in_circle(g), vertex.size=10, vertex.color=pal[V(g)$category], vertex.frame.color="white",
    vertex.label=V(g)$abbr, vertex.label.cex=.75, vertex.label.color=study_colors[["ink"]],
    vertex.label.family="sans", edge.curved=.15, edge.width=sqrt(abs(E(g)$estimate))*4)
  legend("bottomleft",legend=c("Positive correlation","Negative correlation"), col=study_colors[c("red","blue")],lty=1,lwd=3,bty="n",cex=.9)
  legend("bottomright",legend=names(pal), pt.bg=pal, pch=21, col="white", pt.cex=1.8, bty="n", cex=.85)
}

write_summary_csv <- function(x, file) {
  formatted <- x |> mutate(across(where(is.double), ~ifelse(is.na(.x), NA_character_, sprintf("%.17g", .x))))
  readr::write_csv(formatted, file, na="")
}


# server logic
server <- function(input, output, session) {
    pending <- reactiveVal(NULL)
    info <- reactive(as.list(cohorts[cohorts$id == input$cohort,]))
    D <- reactive({
      req(input$cohort %in% cohorts$id)
      i <- info()
      withProgress(message=paste("Loading", i$name, "atlas"), value=.3, load_cohort(i$id, i$version))
    })
    e_choices <- reactive({ d <- D(); setNames(d$evars$evarname, d$evars$evardesc_selector) })
    set_exposure <- function(id) updateSelectizeInput(session, "evarname", choices=e_choices(), selected=id, server=TRUE)

    # Parse URL query parameters: ?cohort=elsa&phenotype=p_bmi
    observe({
      query <- parseQueryString(input$atlas_url_search)
      if (!is.null(query$cohort) && query$cohort %in% cohorts$id) updateSelectInput(session, "cohort", selected=query$cohort)
      pending(query)
    }) |> bindEvent(input$atlas_url_search, once = TRUE)

    observeEvent(D(), {
      d <- D()
      q <- pending()
      sel_p <- if (!is.null(q$phenotype) && q$phenotype %in% d$pvars$pvarname) q$phenotype else if ("p_bmi" %in% d$pvars$pvarname) "p_bmi" else d$pvars$pvarname[1]
      top_e <- d$assoc |> filter(pair_bonferroni_p < 0.05) |> distinct(pair_id, evarname) |> count(evarname, sort=TRUE)
      sel_e <- if (!is.null(q$exposure) && q$exposure %in% d$evars$evarname) q$exposure else if (nrow(top_e)) top_e$evarname[1] else d$evars$evarname[1]
      sel_g <- if (!is.null(q$group) && q$group %in% d$groups) q$group else d$groups[1]
      updateSelectInput(session, "pvarname", choices=setNames(d$pvars$pvarname, d$pvars$pvardesc_selector), selected=sel_p)
      set_exposure(sel_e)
      updateSelectInput(session, "egroup", choices=d$groups, selected=sel_g)
      if (!is.null(q)) {
        if (!is.null(q$phenotype)) updateNavbarPage(session, "main_nav", selected = "Browse By Phenotype")
        if (!is.null(q$exposure)) updateNavbarPage(session, "main_nav", selected = "Browse By Exposure")
        if (!is.null(q$group)) updateNavbarPage(session, "main_nav", selected = "Browse by Exposure Group")
        pending(NULL)
      }
    })

    P_rows <- reactive({ d <- D(); req(input$pvarname %in% d$pvars$pvarname); d$assoc |> filter(pvarname == input$pvarname) })
    E_rows <- reactive({ d <- D(); req(input$evarname %in% d$evars$evarname); d$assoc |> filter(evarname == input$evarname) })
    G_rows <- reactive({ d <- D(); req(input$egroup %in% d$groups); d$assoc |> filter(ecategory == input$egroup) })
    BY_rows <- reactive(D()$assoc |> filter(q < 0.05))
    has_r2 <- reactive(isTRUE(info()$has_r2))

    share <- function(param, value) {
      link <- paste0(input$atlas_site_url, "?cohort=", input$cohort, "&", param, "=", URLencode(value, reserved = TRUE))
      showModal(modalDialog(title = "Shareable Link",
        tags$input(type = "text", value = link, id = "share_link_text", style = "width:100%; padding:8px; font-size:14px;", readonly = "readonly"),
        tags$script(HTML("document.getElementById('share_link_text').select();")),
        footer = modalButton("Close"), easyClose = TRUE))
    }
    # Variable map on the About page: open a variable or group, switching cohort if needed.
    observeEvent(input$atlas_map_open, {
      m <- input$atlas_map_open
      req(m$cohort %in% cohorts$id, m$type %in% c("exposure", "phenotype", "group"), nzchar(m$id))
      q <- setNames(list(m$id), m$type)
      if (!identical(input$cohort, m$cohort)) {
        pending(q); updateSelectInput(session, "cohort", selected=m$cohort)
      } else if (m$type == "group") {
        updateSelectInput(session, "egroup", selected=m$id); updateNavbarPage(session, "main_nav", selected="Browse by Exposure Group")
      } else open_target(m$type, m$id)
    })
    observeEvent(input$copy_pheno_link, share("phenotype", input$pvarname))
    observeEvent(input$copy_expo_link, share("exposure", input$evarname))
    observeEvent(input$copy_group_link, share("group", input$egroup))

    # Sidebar key figures for the current selection.
    stat_cards <- function(rows) {
      pairs <- rows |> distinct(pair_id, .keep_all=TRUE)
      card <- function(value, label, cls="") div(class=paste("stat-card", cls), div(class="stat-value", value), div(class="stat-label", label))
      div(class="stat-cards",
        card(fmt(nrow(pairs)), "pairs tested"),
        card(fmt(sum(pairs$pair_q < 0.05)), "BY q < 0.05", "by"),
        card(fmt(sum(pairs$pair_bonferroni_p < 0.05)), "Bonferroni", "bonf"),
        if (any(!is.na(pairs$r2))) card(sprintf("%.2f%%", 100 * max(pairs$r2, na.rm=TRUE)), "largest ΔR²"))
    }
    output$pheno_stats <- renderUI(stat_cards(P_rows()))
    output$expo_stats <- renderUI(stat_cards(E_rows()))
    output$group_stats <- renderUI(stat_cards(G_rows()))

    # Hover, click and zoom for interactive scatter plots. `pts` returns the plotted data.
    zooms <- reactiveValues()
    open_target <- function(type, id) {
      if (type == "exposure") {
        set_exposure(id); updateNavbarPage(session, "main_nav", selected="Browse By Exposure")
      } else {
        updateSelectInput(session, "pvarname", selected=id); updateNavbarPage(session, "main_nav", selected="Browse By Phenotype")
      }
      session$sendCustomMessage("atlas_scroll_top", list())
    }
    interactive <- function(id, pts, zoom=FALSE) {
      near <- function(ev) { x <- pts(); if (is.null(ev) || !nrow(x)) return(x[0, ]); nearPoints(x, ev, xvar="x", yvar="y", threshold=9, maxpoints=1) }
      observeEvent(input[[paste0(id, "_hover")]], {
        hit <- tryCatch(near(input[[paste0(id, "_hover")]]), error=function(e) NULL)
        ev <- input[[paste0(id, "_hover")]]
        if (is.null(hit) || !nrow(hit)) session$sendCustomMessage("atlas_tip", list(id=id))
        else session$sendCustomMessage("atlas_tip", list(id=id, html=hit$tip[1], left=ev$coords_css$x, top=ev$coords_css$y))
      }, ignoreNULL=FALSE)
      observeEvent(input[[paste0(id, "_click")]], {
        hit <- tryCatch(near(input[[paste0(id, "_click")]]), error=function(e) NULL)
        if (!is.null(hit) && nrow(hit)) open_target(hit$target_type[1], hit$target[1])
      })
      if (zoom) {
        observeEvent(input[[paste0(id, "_brush")]], {
          b <- input[[paste0(id, "_brush")]]
          zooms[[id]] <- list(x=c(b$xmin, b$xmax), y=c(b$ymin, b$ymax))
        })
        observeEvent(input[[paste0(id, "_dblclick")]], zooms[[id]] <- NULL)
        observeEvent(pts(), zooms[[id]] <- NULL)
      }
    }

    r2_plot <- function(rows) {
      validate(need(has_r2(), paste0("ΔR² is not available for ", info()$name, ".")))
      to_plot <- rows |> distinct(pair_id, .keep_all=TRUE) |> transmute(r2_adjusted_vs_base=r2, sig_levels=pair_sig_levels)
      plot_adjusted_r2_cdf(to_plot)
    }
    n_rows <- function(x) max(1, length(unique(x)))
    # Plot heights must not fail before a selection exists, or the plot never redraws.
    safe_height <- function(f) function() tryCatch(f(), error=function(e) 560)

    ## phenotype
    output$pvariable_description <- renderText({ d <- D(); d$pvars$pvardesc[d$pvars$pvarname == input$pvarname][1] })
    output$pvariable_subcategory <- renderText({ d <- D(); d$pvars$pcategory[d$pvars$pvarname == input$pvarname][1] })
    p_strip <- reactive(strip_data(P_rows(), "ecategory", has_r2(), "exposure"))
    p_volcano <- reactive(volcano_data(P_rows(), "exposure"))
    p_est <- reactive(estimate_data(P_rows(), "exposure"))
    interactive("by_phenotype_manhattan_plot", p_strip)
    interactive("by_phenotype_volcano_plot", p_volcano, zoom=TRUE)
    interactive("by_phenotype_estimate_plot", p_est, zoom=TRUE)
    output$by_phenotype_manhattan_plot <- renderPlot(plot_strip(p_strip()), height=safe_height(function() strip_height(n_rows(P_rows()$ecategory))))
    output$by_phenotype_volcano_plot <- renderPlot({
      pts <- p_volcano()
      bg <- D()$assoc |> filter(pcategory == pts$pcategory[1]) |> select(estimate, p.value)
      plot_volcano(pts, bg, zooms$by_phenotype_volcano_plot, label_col="evardesc")
    })
    output$by_phenotype_effect_size <- renderPlot(plot_effect_size_box(P_rows()), height=safe_height(function() strip_height(n_rows(P_rows()$ecategory)) * 1.15))
    output$by_phenotype_r2_plot <- renderPlot(r2_plot(P_rows()))
    output$by_phenotype_estimate_plot <- renderPlot(plot_estimates(p_est(), info(), zooms$by_phenotype_estimate_plot))
    output$by_phenotype_globe_plot <- renderPlot({
      d <- D()
      validate(need(!is.null(d$edges), paste0("Exposure correlation networks are not available for ", info()$name, ".")))
      ids <- P_rows() |> filter(pair_bonferroni_p < 0.05) |> pull(evarname) |> unique()
      validate(need(length(ids) > 0, "No exposures pass the Bonferroni threshold for this phenotype."))
      exposome_globe_plot(globe_data(d, ids))
    })
    output$by_phenotype_globe_legend_table <- renderDT({
      d <- D(); req(!is.null(d$edges))
      ids <- P_rows() |> filter(pair_bonferroni_p < 0.05) |> pull(evarname) |> unique()
      legend <- globe_data(d, ids)$nodes |> select(Abbreviation=abbr, Exposure=label, Category=category)
      datatable(legend, rownames=FALSE, class="compact", options=list(pageLength=10))
    })
    output$by_phenotype_table <- renderReactable(reactable_summary_stats(P_rows()))
    output$by_phenotype_table_download <- downloadHandler(
      filename = function() paste0(input$cohort, "-by_pheno-", input$pvarname, "-", Sys.Date(), ".csv"),
      content = function(file) write_summary_csv(reactable_tibble(P_rows()), file))
    output$exposure_corr_table <- renderReactable({
      d <- D(); req(input$pvarname %in% d$pvars$pvarname)
      x <- d$psim |> filter(x == input$pvarname) |> left_join(d$pvars, by=c("y"="pvarname")) |>
        select(Phenotype=pvardesc, Category=pcategory, Correlation=r, Shared=n_shared) |> arrange(desc(Correlation))
      reactable(x, searchable=TRUE, highlight=TRUE, columns=list(Correlation=colDef(format=colFormat(digits=3))))
    })

    ## exposure
    output$evariable_description <- renderText({ d <- D(); d$evars$evardesc[d$evars$evarname == input$evarname][1] })
    output$evariable_subcategory <- renderText({ d <- D(); d$evars$ecategory[d$evars$evarname == input$evarname][1] })
    e_volcano <- reactive(volcano_data(E_rows(), "phenotype"))
    e_strip <- reactive(strip_data(E_rows(), "pcategory", has_r2(), "phenotype"))
    e_est <- reactive(estimate_data(E_rows(), "phenotype"))
    interactive("by_exposure_volcano_plot", e_volcano, zoom=TRUE)
    interactive("by_exposure_strip_plot", e_strip)
    interactive("by_exposure_estimate_plot", e_est, zoom=TRUE)
    output$by_exposure_volcano_plot <- renderPlot({
      pts <- e_volcano()
      bg <- D()$assoc |> filter(ecategory == pts$ecategory[1]) |> select(estimate, p.value)
      plot_volcano(pts, bg, zooms$by_exposure_volcano_plot, label_col="pvardesc")
    })
    output$by_exposure_strip_plot <- renderPlot(plot_strip(e_strip()), height=safe_height(function() strip_height(n_rows(E_rows()$pcategory))))
    output$by_exposure_r2_plot <- renderPlot(r2_plot(E_rows()))
    output$by_exposure_estimate_plot <- renderPlot(plot_estimates(e_est(), info(), zooms$by_exposure_estimate_plot))
    output$by_exposure_context_plot <- renderPlot({
      rows <- E_rows() |> filter(q < 0.05)
      validate(need(nrow(rows) > 0, "No coefficients with BY q < 0.05 for this exposure."))
      desc <- "Selected exposure"
      other <- BY_rows() |> filter(evarname != input$evarname) |> transmute(cat_subcat=ecategory, estimate)
      plot_context(bind_rows(rows |> transmute(cat_subcat=desc, estimate), other), desc)
    }, height=safe_height(function() max(360, 90 + 20 * (length(D()$groups) + 1))))
    output$by_exposure_table <- renderReactable(reactable_summary_stats(E_rows()))
    output$by_exposure_table_download <- downloadHandler(
      filename = function() paste0(input$cohort, "-by_expo-", input$evarname, "-", Sys.Date(), ".csv"),
      content = function(file) write_summary_csv(reactable_tibble(E_rows()), file))
    output$phenotype_corr_table <- renderReactable({
      d <- D(); req(input$evarname %in% d$evars$evarname)
      own <- d$profiles |> filter(evarname == input$evarname)
      prof <- d$profiles |> left_join(d$evars |> select(evarname, evardesc), by="evarname") |>
        transmute(profile_id, label=paste0(evardesc, " [", comparison, "]"))
      x <- d$esim |> filter(x %in% own$profile_id) |>
        left_join(prof |> rename(y=profile_id, Exposure=label), by="y") |>
        left_join(own |> transmute(x=profile_id, Selected=comparison), by="x") |>
        select(Exposure, Selected, Correlation=r, Shared=n_shared) |> arrange(desc(Correlation))
      reactable(x, searchable=TRUE, highlight=TRUE, columns=list(Correlation=colDef(format=colFormat(digits=3))))
    })

    ## exposure group
    output$egroup_description <- renderText(input$egroup)
    g_volcano <- reactive(volcano_data(G_rows(), "exposure"))
    g_strip <- reactive(strip_data(G_rows(), "pcategory", has_r2(), "exposure"))
    g_est <- reactive(estimate_data(G_rows(), "exposure"))
    interactive("by_exposure_group_volcano_plot", g_volcano, zoom=TRUE)
    interactive("by_exposure_group_strip_plot", g_strip)
    interactive("by_exposure_group_estimate_plot", g_est, zoom=TRUE)
    output$by_exposure_group_volcano_plot <- renderPlot(plot_volcano(g_volcano(), NULL, zooms$by_exposure_group_volcano_plot, label_col="evardesc"))
    output$by_exposure_group_strip_plot <- renderPlot(plot_strip(g_strip()), height=safe_height(function() strip_height(n_rows(G_rows()$pcategory))))
    output$by_exposure_group_r2_plot <- renderPlot(r2_plot(G_rows()))
    output$by_exposure_group_estimate_plot <- renderPlot(plot_estimates(g_est(), info(), zooms$by_exposure_group_estimate_plot))
    output$by_exposure_group_context_plot <- renderPlot({
      req(input$egroup %in% D()$groups)
      plot_context(BY_rows() |> transmute(cat_subcat=ecategory, estimate), input$egroup)
    }, height=safe_height(function() max(360, 90 + 20 * length(D()$groups))))
    output$by_exposure_group_table <- renderReactable(reactable_summary_stats(G_rows()))
    output$by_exposure_group_table_download <- downloadHandler(
      filename = function() paste0(input$cohort, "-by_expo_group-", input$egroup, "-", Sys.Date(), ".csv"),
      content = function(file) write_summary_csv(reactable_tibble(G_rows()), file))

    ## catalogs
    output$e_catalog_table <- renderReactable({
      reactable(D()$evars |> select(ID=evarname, Category=ecategory, Description=evardesc),
        filterable = TRUE, searchable = TRUE, highlight = TRUE, pageSizeOptions = c(50, 100, 200), showPageSizeOptions = TRUE)
    })
    output$p_catalog_table <- renderReactable({
      reactable(D()$pvars |> select(ID=pvarname, Category=pcategory, Description=pvardesc),
        filterable = TRUE, searchable = TRUE, highlight = TRUE, pageSizeOptions = c(50, 100, 200), showPageSizeOptions = TRUE)
    })

    ## downloads
    output$figure_preview <- renderUI({
      req(input$figure)
      f <- figure_files[as.integer(input$figure),]
      href <- paste0("research/", f$file, "?v=", substr(f$sha256, 1, 16))
      label <- if (grepl("\\.pdf$", f$source_file, ignore.case=TRUE)) "Download PDF" else "Download PNG"
      tagList(p(a(label, href=href, download=f$source_file), " · ", a("Open full resolution", href=href, target="_blank")),
        a(href=href, target="_blank", img(`data-atlas-src`=paste0("research/", f$preview, "?v=", substr(f$preview_sha256, 1, 16)), alt=f$title, style="max-width:100%;height:auto;")))
    })
    output$publication_table_preview <- renderUI({
      req(input$publication_table)
      t <- table_files[as.integer(input$publication_table),]
      tagList(p(a("Download Excel", href=paste0("research/", t$file, "?v=", substr(t$sha256, 1, 16)), download=t$source_file), " · ",
        a("Open table preview", href=paste0(research_page, "#", t$id), target="_blank")),
        tags$iframe(`data-atlas-src`=paste0(research_page, "&embedded=1#", t$id), title=t$label,
          style="width:100%;height:800px;border:0;", loading="lazy"))
    })
}

shinyApp(ui, server)
