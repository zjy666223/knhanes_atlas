#!/bin/zsh
# Usage: ATLAS_SOURCE=<folder holding analysis_2, CHARLS纵向图谱, ELISA纵向 and 多队列验证> ./02_构建.command
set -eu
atlas_root="$(cd -- "$(dirname -- "$0")" && pwd)"
: "${ATLAS_SOURCE:?Set ATLAS_SOURCE to the folder that holds the three atlases}"
export LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
mkdir -p "$atlas_root/work" "$atlas_root/checks"
cd "$atlas_root"
Rscript --vanilla scripts/cohorts.R > checks/cohorts.log 2>&1
Rscript --vanilla scripts/variable_map.R > checks/variable_map.log 2>&1
python3 -B scripts/cross_figure.py
python3 -B scripts/figures.py
Rscript --vanilla scripts/research.R > checks/research.log 2>&1
python3 -B scripts/publication-ui.py
python3 -B scripts/bundle.py
(cd src && Rscript -e 'app<-new.env(parent=globalenv()); suppressPackageStartupMessages(sys.source("app.R", envir=app)); writeLines(htmltools::renderTags(app$ui)$html, "../work/ui.html")')
python3 -B scripts/shell.py
python3 -B scripts/manifest.py
