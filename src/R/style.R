# Study-wide colors are named so filtering cannot change their meaning.
study_colors <- c(blue='#2F7EB5', red='#E0533D', gold='#E3A43B',
  grey='#BCC5CE', pale='#E3E9EF', band='#F5F7FA', ink='#1F2D3A', muted='#5B6875')
sig_colors <- c('> BY & Bonf.'='#BCC5CE', 'BY<0.05'='#2F7EB5', 'Bonf.<0.05'='#E0533D')
sig_labels <- c('> BY & Bonf.'='Not significant', 'BY<0.05'='BY q < 0.05', 'Bonf.<0.05'='Bonferroni P < 0.05')
sig_sizes <- c('> BY & Bonf.'=1.3, 'BY<0.05'=2.1, 'Bonf.<0.05'=2.5)
sig_alpha <- c('> BY & Bonf.'=.45, 'BY<0.05'=.85, 'Bonf.<0.05'=.9)

study_theme <- function(base_size=13) {
  theme_minimal(base_size=base_size, base_family='sans') + theme(
    panel.grid.minor=element_blank(),
    panel.grid.major=element_line(color='#E8ECF0', linewidth=.35),
    axis.ticks=element_blank(),
    axis.text=element_text(color=study_colors[['muted']]),
    axis.title=element_text(color=study_colors[['ink']], size=rel(.92)),
    legend.position='top', legend.justification='left', legend.title=element_blank(),
    legend.text=element_text(size=11.5, color=study_colors[['ink']]),
    legend.margin=margin(0, 0, 2, 0),
    strip.text=element_text(face='bold', hjust=0, size=12.5, color=study_colors[['ink']]),
    panel.spacing=unit(16, 'pt'),
    plot.title=element_text(size=14, face='bold', color=study_colors[['ink']]),
    plot.margin=margin(8, 14, 8, 8))
}
study_sig_color <- function() {
  scale_color_manual(values=sig_colors, breaks=names(sig_colors), limits=names(sig_colors), labels=unname(sig_labels), drop=FALSE,
    guide=guide_legend(override.aes=list(size=3.2, alpha=1, shape=16)))
}
study_sig_fill <- function() {
  scale_fill_manual(values=sig_colors, breaks=names(sig_colors), labels=unname(sig_labels), drop=FALSE)
}
study_sig_size <- function() scale_size_manual(values=sig_sizes, limits=names(sig_sizes), drop=FALSE, guide='none')
study_sig_alpha <- function() scale_alpha_manual(values=sig_alpha, limits=names(sig_alpha), drop=FALSE, guide='none')
study_context_fill <- function() {
  scale_fill_manual(values=c(red=study_colors[['blue']], black='#C9D3DD'))
}
