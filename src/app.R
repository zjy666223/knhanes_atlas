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
fmt <- function(x) format(x, big.mark=",", scientific=FALSE, trim=TRUE)
flow <- figure_files[figure_files$id == "extended-1",]
flow_src <- paste0("research/", flow$preview, "?v=", substr(flow$preview_sha256, 1, 16))

cohort_table <- tags$table(class="cohort-summary",
  tags$thead(tags$tr(lapply(c("Cohort","Design","Period","Exposures","Phenotypes","Pairs","Coefficients","BY q < 0.05 pairs","Bonferroni pairs"), tags$th))),
  tags$tbody(lapply(seq_len(nrow(cohorts)), function(i) with(cohorts[i,], tags$tr(
    tags$td(name), tags$td(design), tags$td(period), tags$td(fmt(exposures)), tags$td(fmt(phenotypes)),
    tags$td(fmt(pairs)), tags$td(fmt(coefficients)), tags$td(fmt(pair_BY)), tags$td(fmt(pair_bonferroni)))))))

## ui
ui <- navbarPage("Exposome–Phenome Atlas", id = "main_nav",
    header = div(class="cohort-bar", selectInput("cohort", "Cohort", choices=cohort_choices, selected="knhanes", width="280px")),
    tabPanel("About",
      mainPanel(width=10,
        h1("The Exposome–Phenome Atlases of KNHANES, CHARLS and ELSA"),
        a(href=flow_src, target="_blank",
          img(`data-atlas-src`=flow_src, class="study-flowchart", alt="KNHANES atlas construction workflow (Extended Data Figure 1).")),
        h2("Overview"),
        p("This site presents three exposure–phenotype association atlases: a cross-sectional atlas of Korean adults (KNHANES) and two longitudinal atlases of middle-aged and older adults in China (CHARLS) and England (ELSA). Each atlas tests every eligible exposure against every quantitative phenotype in a single-exposure model and corrects for multiple testing with the Benjamini–Yekutieli (BY) and Bonferroni procedures."),
        cohort_table,
        h2("Using the atlas"),
        p("Choose a cohort at the top of the page, then browse by phenotype, exposure or exposure group. Search the selectors, switch plot tabs, sort and search the summary tables, or download the results. The exposure and phenotype catalogs list all analysed variables of the selected cohort."),
        h2("Analysis definitions"),
        tags$ul(lapply(seq_len(nrow(cohorts)), function(i) tags$li(tags$b(cohorts$name[i]), ": ", cohorts$model[i], ". ", cohorts$sig_note[i]))),
        p("Phenotypes are standardized, so coefficients are in phenotype standard deviations per exposure contrast. In the longitudinal atlases each participant contributes the earliest eligible exposure measurement and the next valid phenotype measurement. Model comparison plots show the comparison model on the x axis and the main model on the y axis. ΔR² is the additional variance explained by the exposure beyond covariates; it is not available for ELSA."),
        p("Variable labels and categories of CHARLS and ELSA were translated into English from the variable catalogues of those atlases."),
        h2("Data and software"),
        p(a("ZJR analysis software", href="https://github.com/zjy666223/ZJR")),
        p(a("Data and figure downloads", href="#", onclick="$('a[data-value=\"Downloads\"]').tab('show');return false;"))
      )
    ),
    tabPanel("Browse By Phenotype",
        sidebarPanel(
            selectInput("pvarname", h3("By Phenotype"), choices=NULL),
            actionButton("copy_pheno_link", "Copy Link to This Phenotype", icon = icon("link"))
        ),
        mainPanel(
            h1(textOutput("pvariable_description")),
            h2("Category:", textOutput("pvariable_subcategory")),
            tabsetPanel(type = "tabs",
                tabPanel("-log(P) vs. Exposure Group", plotOutput("by_phenotype_manhattan_plot", height="560px")),
                tabPanel("Effect Sizes", plotOutput("by_phenotype_effect_size", height = "700px"), p("Absolute standardized coefficients by exposure group.")),
                tabPanel("R^2", plotOutput("by_phenotype_r2_plot")),
                tabPanel("-log(P) vs. Effect Size", plotOutput("by_phenotype_volcano_plot"),
                         p("Points in the background depict summary stats for the entire phenotype category")),
                tabPanel("Globe", plotOutput("by_phenotype_globe_plot"),
                        p("Nodes are exposure measurements associated with the phenotype (Bonferroni). Edges show exposure correlations with |r| > 0.25 and Bonferroni P < 0.05; up to 100 strongest edges are displayed. Available for KNHANES."),
                        h3("Globe Abbreviation Legend"),
                         DTOutput("by_phenotype_globe_legend_table")),
                tabPanel("Model comparison", plotOutput("by_phenotype_estimate_plot"))
            ),
            h3("Summary Statistics"),
            reactableOutput("by_phenotype_table"),
            downloadButton("by_phenotype_table_download", "Download Summary Statistics"),
            h3("Similar Phenotypes"), p("Association-profile Pearson correlation; coefficients with P ≥ 0.10 set to zero, with at least 20 shared coefficients."),
            reactableOutput("exposure_corr_table")
        )
    ),

    tabPanel("Browse By Exposure",
             sidebarPanel(
                 selectInput("evarname", h3("By Exposure"), choices=NULL),
                 actionButton("copy_expo_link", "Copy Link to This Exposure", icon = icon("link"))
             ),
             mainPanel(
               h1(textOutput("evariable_description")),
               h2("Category:", textOutput("evariable_subcategory")),
               tabsetPanel(type = "tabs",
                           tabPanel("-log(P) vs. Effect Size", plotOutput("by_exposure_volcano_plot"),p("Points in the background depict summary stats for the entire exposure category")),
                           tabPanel("ES Histogram", plotOutput("by_exposure_context_plot", height="700px"), p("Coefficients with BY q < 0.05")),
                           tabPanel("R^2", plotOutput("by_exposure_r2_plot")),
                           tabPanel("Model comparison", plotOutput("by_exposure_estimate_plot"))
               ),
               h3("Summary Statistics"),
               reactableOutput("by_exposure_table"),
               downloadButton("by_exposure_table_download", "Download Summary Statistics"),
               h3("Similar Exposures"), p("Association-profile similarity. Profiles are defined for each exposure contrast."),
               reactableOutput("phenotype_corr_table")
             )
    ),

    tabPanel("Browse by Exposure Group",
               sidebarPanel(
               selectInput("egroup", h3("By Group"), choices=NULL),
               actionButton("copy_group_link", "Copy Link to This Group", icon = icon("link"))
             ),
             mainPanel(
               h1(textOutput("egroup_description")),
               tabsetPanel(type="tabs",
                           tabPanel("-log(P) vs. Effect Size", plotOutput("by_exposure_group_volcano_plot")),
                           tabPanel("ES Histogram", plotOutput("by_exposure_group_context_plot", height="700px")),
                           tabPanel("R^2", plotOutput("by_exposure_group_r2_plot")),
                           tabPanel("Model comparison", plotOutput("by_exposure_group_estimate_plot"))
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
      tags$li(a(paste(cohorts$name[i], "associations (CSV, gzip)"), href=paste0("research/data/", cohorts$id[i], "_associations.csv.gz"), download=NA)))),
    p(a("Browse all figures and tables", href="research/index.html", target="_blank")),
    h3("Study figures"),
    selectInput("figure", "Select a figure", choices=setNames(seq_len(nrow(figure_files)),figure_files$title)),
    uiOutput("figure_preview"),
    h3("KNHANES study tables"),
    p(a("Download complete workbook", href="research/tables/Supplementary_Tables_KNHANES.xlsx", download="Supplementary_Tables_KNHANES.xlsx")),
    selectInput("publication_table", "Select a table", choices=setNames(seq_len(nrow(table_files)), paste(table_files$label, table_files$title, sep=" · "))),
    uiOutput("publication_table_preview")
  ))
)

ui <- tagList(tags$head(includeCSS("www/study.css")), includeScript("www/browser.js"), ui)

### table and figure functions

plot_adjusted_r2_cdf <- function(to_plot) {
  p <- ggplot(to_plot, aes(r2_adjusted_vs_base, color=sig_levels))
  p <- p + stat_ecdf() + scale_x_continuous(labels=scales::label_percent()) + study_sig_color()
  p <- p + study_theme() + xlab("Additional variance explained (ΔR²)") + ylab("Cumulative proportion of pairs")
  p + theme(legend.position = "bottom")
}

plot_volcano <- function(to_plot, bg=NULL) {
  validate(need(nrow(to_plot) > 0, "No associations for this selection."))
  p <- ggplot(to_plot, aes(estimate, -log10(p.value), color=sig_levels))
  if(!is.null(bg)) p <- p + geom_point(data=bg, aes(estimate, -log10(p.value)), inherit.aes=FALSE, color="grey60", alpha=.03, size=.6)
  p <- p + geom_point(shape = 1, size = 1)
  p <- p + scale_x_continuous() + study_sig_color()
  p + study_theme() + xlab("Standardized coefficient β (original contrast)") + ylab("−log10 coefficient P (capped at 20)")
}

plot_estimates <- function(to_plot, info) {
  to_plot <- to_plot |> filter(!is.na(estimate_alt))
  validate(need(nrow(to_plot)>0, "No model comparison available for this selection."))
  p <- ggplot(to_plot, aes(x=estimate_alt, y=estimate))
  p <- p + geom_point(shape = 1, size = 1.7, color = study_colors[["blue"]]) + geom_abline(linetype="dashed")
  p + xlab(paste0(info$comparison_x, " β")) + ylab(paste0(info$comparison_y, " β")) + study_theme()
}

reactable_tibble <- function(meta_obj) {
  meta_obj |> transmute(p_description=pvardesc, e_description=evardesc, comparison,
    effect.size=estimate, ci_low, ci_high, r.squared=r2,
    p.value, BY=q, Bonferroni=bonferroni_p, sig_levels=as.character(sig_levels),
    total_sample_size=n, n_years, exposure_id=evarname, phenotype_id=pvarname, pair_id)
}

reactable_summary_stats <- function(meta_obj) {
  display <- reactable_tibble(meta_obj)
  has_r2 <- any(!is.na(display$r.squared))
  reactable(display, defaultSorted=if (has_r2) list(r.squared="desc") else list(p.value="asc"), searchable=TRUE,
    defaultPageSize=10, showPageSizeOptions=TRUE, pageSizeOptions=c(10,25,50),
    compact=TRUE, defaultColDef=colDef(minWidth=85), columns=list(
      p_description=colDef(name="Phenotype",minWidth=145),
      e_description=colDef(name="Exposure",minWidth=170),
      comparison=colDef(name="Contrast",minWidth=125),
      effect.size=colDef(name="β",format=colFormat(digits=3)),
      ci_low=colDef(name="95% CI low",format=colFormat(digits=3)),
      ci_high=colDef(name="95% CI high",format=colFormat(digits=3)),
      r.squared=colDef(name="ΔR²",format=colFormat(digits=4),show=has_r2),
      p.value=colDef(name="P",cell=function(v) format(v,digits=3,scientific=TRUE)),
      BY=colDef(name="BY q",cell=function(v) format(v,digits=3,scientific=TRUE)),
      Bonferroni=colDef(show=FALSE),sig_levels=colDef(name="Significance",minWidth=110),
      total_sample_size=colDef(name="N",format=colFormat(separators=TRUE)),
      n_years=colDef(name="Years",show=any(!is.na(display$n_years))),
      exposure_id=colDef(show=FALSE),phenotype_id=colDef(show=FALSE),pair_id=colDef(show=FALSE)))
}

plot_manhattan <- function(to_plot, has_r2) {
  PCAP <- 20
  validate(need(nrow(to_plot) > 0, "No associations for this selection."))
  order <- to_plot |> group_by(ecategory) |> summarize(score=mean(-log10(p.value))) |> arrange(-score) |> mutate(group_number=row_number())
  to_plot <- to_plot |> left_join(order |> select(ecategory, group_number), by="ecategory")
  eplot_order <- to_plot |> distinct(evarname, ecategory, group_number) |> arrange(group_number) |> mutate(order_number = row_number())
  xaxis_labels <- eplot_order |> group_by(group_number, ecategory) |> summarize(med_x=round(median(order_number)), max_x=max(order_number), .groups="drop")
  to_plot <- to_plot |> left_join(eplot_order |> select(evarname, order_number), by="evarname")
  base <- function(y) ggplot(to_plot |> arrange(order_number), aes(order_number, {{y}})) +
    geom_point(aes(color=sig_levels), shape=20) + study_sig_color() +
    scale_x_continuous(breaks = xaxis_labels$med_x, labels = stringr::str_wrap(xaxis_labels$ecategory, 20)) +
    geom_vline(data=xaxis_labels, aes(xintercept=max_x+.5), linetype='dotted', col='black') + study_theme() + xlab("")
  p1 <- base(-log10(p.value)) + scale_y_continuous(limits=c(0, PCAP+1)) + ylab("−log10 P (capped at 20)")
  if (!has_r2) return(p1 + theme(axis.text.x = element_text(angle = 90, vjust = 0.5, hjust = 1, size=8)))
  p1 <- p1 + theme(axis.text.x = element_blank())
  p2 <- base(r2) + ylab("ΔR²") + theme(axis.text.x = element_text(angle = 90, vjust = 0.5, hjust = 1, size=8))
  legend <- cowplot::get_legend(p1 + theme(legend.position="top"))
  panels <- cowplot::plot_grid(p1 + theme(legend.position="none"), p2 + theme(legend.position="none"), nrow=2, rel_heights=c(1,1.4))
  combined <- gridExtra::arrangeGrob(legend, panels, ncol=1,
    heights=grid::unit.c(sum(legend$height), grid::unit(1,"npc")-sum(legend$height)))
  cowplot::ggdraw() + cowplot::draw_grob(grid::grobTree(combined))
}

plot_effect_size_box <- function(to_plot) {
  validate(need(nrow(to_plot) > 0, "No associations for this selection."))
  ggplot(to_plot, aes(x = factor(ecategory), y = abs(estimate), fill = sig_levels)) +
    geom_boxplot(outlier.size = 1, alpha = 0.8) + coord_flip() +
    xlab("Exposure group") + ylab("Absolute standardized coefficient |β|") +
    study_sig_fill() + study_theme() + theme(legend.position = "bottom")
}

plot_context <- function(to_plot, focus) {
  validate(need(any(to_plot$cat_subcat == focus), "No coefficients with BY q < 0.05 for this selection."))
  to_plot <- to_plot |> mutate(col=ifelse(cat_subcat == focus, 'red', 'black'),
    cat_subcat=fct_relevel(factor(cat_subcat), focus, after = 0))
  ggplot(to_plot, aes(y=cat_subcat, x=estimate, fill=col)) +
    geom_density_ridges(scale = 2.1, alpha=.85, color="#78909A", linewidth=.3) + scale_x_continuous() +
    study_theme() + ylab("") + xlab("Standardized coefficient β") + study_context_fill() + theme(legend.position = "none")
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
  pal <- setNames(grDevices::hcl.colors(max(length(cats), 2), "Dark 3")[seq_along(cats)], cats)
  E(g)$color <- ifelse(E(g)$estimate>0,study_colors[["red"]],study_colors[["blue"]])
  par(mar=c(0,0,0,0))
  plot(g, layout=layout_in_circle(g), vertex.size=10, vertex.color=pal[V(g)$category],
    vertex.label=V(g)$abbr, vertex.label.cex=.7, vertex.label.color=study_colors[["ink"]],
    vertex.label.family="sans", edge.curved=FALSE, edge.width=sqrt(abs(E(g)$estimate))*4)
  legend("bottomleft",legend=c("Positive","Negative"), col=study_colors[c("red","blue")],lty=1,lwd=2,bty="n",cex=.85)
  legend("bottomright",legend=names(pal), fill=pal, bty="n", cex=.75)
}

write_summary_csv <- function(x, file) {
  formatted <- x |> mutate(across(where(is.double), ~ifelse(is.na(.x), NA_character_, sprintf("%.17g", .x))))
  readr::write_csv(formatted, file, na="")
}

cap_p <- function(x) x |> mutate(p.value = ifelse(p.value < 1e-20, 1e-20, p.value))

# server logic
server <- function(input, output, session) {
    pending <- reactiveVal(NULL)
    info <- reactive(as.list(cohorts[cohorts$id == input$cohort,]))
    D <- reactive({
      req(input$cohort %in% cohorts$id)
      i <- info()
      withProgress(message=paste("Loading", i$name, "atlas"), value=.3, load_cohort(i$id, i$version))
    })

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
      top_e <- d$assoc |> filter(pair_sig_levels == "Bonf.<0.05") |> count(evarname, sort=TRUE)
      sel_e <- if (!is.null(q$exposure) && q$exposure %in% d$evars$evarname) q$exposure else if (nrow(top_e)) top_e$evarname[1] else d$evars$evarname[1]
      sel_g <- if (!is.null(q$group) && q$group %in% d$groups) q$group else d$groups[1]
      updateSelectInput(session, "pvarname", choices=setNames(d$pvars$pvarname, d$pvars$pvardesc_selector), selected=sel_p)
      updateSelectInput(session, "evarname", choices=setNames(d$evars$evarname, d$evars$evardesc_selector), selected=sel_e)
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

    share <- function(param, value) {
      link <- paste0(input$atlas_site_url, "?cohort=", input$cohort, "&", param, "=", URLencode(value, reserved = TRUE))
      showModal(modalDialog(title = "Shareable Link",
        tags$input(type = "text", value = link, id = "share_link_text", style = "width:100%; padding:8px; font-size:14px;", readonly = "readonly"),
        tags$script(HTML("document.getElementById('share_link_text').select();")),
        footer = modalButton("Close"), easyClose = TRUE))
    }
    observeEvent(input$copy_pheno_link, share("phenotype", input$pvarname))
    observeEvent(input$copy_expo_link, share("exposure", input$evarname))
    observeEvent(input$copy_group_link, share("group", input$egroup))

    r2_plot <- function(rows) {
      validate(need(isTRUE(info()$has_r2), paste0("ΔR² is not available for ", info()$name, ".")))
      to_plot <- rows |> distinct(pair_id, .keep_all=TRUE) |> transmute(r2_adjusted_vs_base=r2, sig_levels=pair_sig_levels)
      plot_adjusted_r2_cdf(to_plot)
    }

    ## phenotype
    output$pvariable_description <- renderText({ d <- D(); d$pvars$pvardesc[d$pvars$pvarname == input$pvarname][1] })
    output$pvariable_subcategory <- renderText({ d <- D(); d$pvars$pcategory[d$pvars$pvarname == input$pvarname][1] })
    output$by_phenotype_volcano_plot <- renderPlot({
      rows <- P_rows()
      bg <- D()$assoc |> filter(pcategory == rows$pcategory[1]) |> select(estimate, p.value)
      plot_volcano(cap_p(rows), cap_p(bg))
    })
    output$by_phenotype_manhattan_plot <- renderPlot(plot_manhattan(cap_p(P_rows()), isTRUE(info()$has_r2)))
    output$by_phenotype_effect_size <- renderPlot(plot_effect_size_box(P_rows()))
    output$by_phenotype_r2_plot <- renderPlot(r2_plot(P_rows()))
    output$by_phenotype_estimate_plot <- renderPlot(plot_estimates(P_rows(), info()))
    output$by_phenotype_globe_plot <- renderPlot({
      d <- D()
      validate(need(!is.null(d$edges), paste0("Exposure correlation networks are not available for ", info()$name, ".")))
      ids <- P_rows() |> filter(sig_levels == "Bonf.<0.05") |> pull(evarname) |> unique()
      validate(need(length(ids) > 0, "No exposures pass the Bonferroni threshold for this phenotype."))
      exposome_globe_plot(globe_data(d, ids))
    })
    output$by_phenotype_globe_legend_table <- renderDT({
      d <- D(); req(!is.null(d$edges))
      ids <- P_rows() |> filter(sig_levels == "Bonf.<0.05") |> pull(evarname) |> unique()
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
      reactable(x, searchable=TRUE, columns=list(Correlation=colDef(format=colFormat(digits=3))))
    })

    ## exposure
    output$evariable_description <- renderText({ d <- D(); d$evars$evardesc[d$evars$evarname == input$evarname][1] })
    output$evariable_subcategory <- renderText({ d <- D(); d$evars$ecategory[d$evars$evarname == input$evarname][1] })
    output$by_exposure_volcano_plot <- renderPlot({
      rows <- E_rows()
      bg <- D()$assoc |> filter(ecategory == rows$ecategory[1]) |> select(estimate, p.value)
      plot_volcano(cap_p(rows), cap_p(bg))
    })
    output$by_exposure_r2_plot <- renderPlot(r2_plot(E_rows()))
    output$by_exposure_estimate_plot <- renderPlot(plot_estimates(E_rows(), info()))
    output$by_exposure_context_plot <- renderPlot({
      rows <- E_rows() |> filter(q < 0.05)
      validate(need(nrow(rows) > 0, "No coefficients with BY q < 0.05 for this exposure."))
      desc <- paste0("Selected exposure (", input$evarname, ")")
      other <- BY_rows() |> filter(evarname != input$evarname) |> transmute(cat_subcat=ecategory, estimate)
      plot_context(bind_rows(rows |> transmute(cat_subcat=desc, estimate), other), desc)
    })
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
      reactable(x, searchable=TRUE, columns=list(Correlation=colDef(format=colFormat(digits=3))))
    })

    ## exposure group
    output$egroup_description <- renderText(input$egroup)
    output$by_exposure_group_volcano_plot <- renderPlot(plot_volcano(cap_p(G_rows())))
    output$by_exposure_group_r2_plot <- renderPlot(r2_plot(G_rows()))
    output$by_exposure_group_estimate_plot <- renderPlot(plot_estimates(G_rows(), info()))
    output$by_exposure_group_context_plot <- renderPlot({
      req(input$egroup %in% D()$groups)
      plot_context(BY_rows() |> transmute(cat_subcat=ecategory, estimate), input$egroup)
    })
    output$by_exposure_group_table <- renderReactable(reactable_summary_stats(G_rows()))
    output$by_exposure_group_table_download <- downloadHandler(
      filename = function() paste0(input$cohort, "-by_expo_group-", input$egroup, "-", Sys.Date(), ".csv"),
      content = function(file) write_summary_csv(reactable_tibble(G_rows()), file))

    ## catalogs
    output$e_catalog_table <- renderReactable({
      reactable(D()$evars |> select(ID=evarname, Category=ecategory, Description=evardesc),
        filterable = TRUE, searchable = TRUE, pageSizeOptions = c(50, 100, 200), showPageSizeOptions = TRUE)
    })
    output$p_catalog_table <- renderReactable({
      reactable(D()$pvars |> select(ID=pvarname, Category=pcategory, Description=pvardesc),
        filterable = TRUE, searchable = TRUE, pageSizeOptions = c(50, 100, 200), showPageSizeOptions = TRUE)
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
        a("Open table preview", href=paste0("research/index.html#", t$id), target="_blank")),
        tags$iframe(`data-atlas-src`=paste0("research/index.html?embedded=1#", t$id), title=t$label,
          style="width:100%;height:800px;border:0;", loading="lazy"))
    })
}

shinyApp(ui, server)
