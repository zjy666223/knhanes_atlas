# knhanes_atlas

KNHANES（横断面）、CHARLS 与 ELSA（纵向）暴露—表型关联在线交互图谱。保留原 Shiny 界面，用浏览器运行 R，无需 R 服务器。页面顶部可切换队列。

**网站：** https://zjy666223.github.io/knhanes_atlas/

**仓库：** https://github.com/zjy666223/knhanes_atlas

## 打开查看

双击 `01_预览.command`，或在本地服务运行时打开：

http://127.0.0.1:8848/knhanes_atlas/

首页、研究流程图和文件下载先显示，R 交互功能在后台启动。加载完成时保持当前阅读位置；提前选择栏目，会在准备好后自动打开。交互启动时间取决于访问者的网速和电脑。

启动程序包从约 99 MiB 精简到 53 MiB（49 个包）；效应振动明细在进入模块时按表型读取。首次启动不再刷新整页，更新通过构建标识获取新版应用，同时复用浏览器中的运行环境缓存。

运行文件在后台每次下载 4 个，并保存在浏览器缓存中。更新运行环境时只清理本站旧缓存；程序包清单单独刷新，避免继续读取旧版依赖。浏览器无法保存缓存时仍可通过网络加载。

本次 GitHub Pages 实测：首页约 2.3 秒显示，首次交互约 44 秒可用，缓存后约 12 秒。加载期间可阅读研究内容或直接下载文件；结果来自本次浏览器测试，具体速度随网络和设备变化。

## 当前内容（2026-12-14 更新）

- KNHANES：analysis_2 回归筛选（01_回归筛选.xlsx）后的图谱，509 项暴露、177 项定量表型，48,202 对、63,159 个系数，BY 显著 9,688 对、Bonferroni 4,942 对；暴露相关网络与基础模型比较来自 analysis_2。
- CHARLS：02_回归筛选.xlsx 中已有 M1 结果的 315 项暴露、69 项表型；主模型（调整基线表型）14,000 对，BY 271 对、Bonferroni 120 对；ΔR² 来自单暴露方差结果；模型比较为不调整基线的完整模型；分组按筛选表的一级分类和二级分组。
- ELSA：01_回归筛选.xlsx 中已有 M1 结果的 975 项暴露、82 项表型；主模型（调整基线表型）46,825 对，在筛选范围内用原总体 P 重新做 BY 和 Bonferroni 校正（未重跑回归），BY 1,767 对、Bonferroni 901 对；ΔR² 与模型比较同上；分组按筛选表的一级分类和二级分组。
- 图件：analysis_2/03_图片 的 19 张图与多队列重复关联图；表格：Supplementary_Tables_KNHANES.xlsx 全部 16 张表。
- 旧版效应振动模块与旧结果文件已移除，未重新拟合任何模型。

## 文件位置

- `site/`：待发布的网站，约 363 MiB，包含 R 运行环境、研究结果及程序包；此大小不等于首次下载量。上一版包文件暂留供旧页面访问，启动清单只包含当前需要的包。
- `src/`：迁移后的 Shiny 源码。
- `scripts/`：转换、构建和检查脚本。
- `checks/`：核验结果、截图和下载样本；不上传 GitHub。
- `work/`：本项目构建工具、浏览器缓存和临时文件；不上传 GitHub。

所有新文件均在本文件夹内。

## GitHub Pages

仓库使用 GitHub Actions 发布。向 `main` 分支推送更新后，工作流自动发布 `site/`。发布记录可在仓库的 **Actions** 页面查看。

GitHub Pages 网址可直接供审稿人访问，不要求访问者安装 R。浏览器需支持 WebAssembly 和 Service Worker。

运行环境和 R 程序包随网站保存，访问时不从第三方仓库临时安装。构建记录见 `site/build.json`。

## 重新构建

在 R（data.table、readxl、writexl、jsonlite）与 pdftoppm 可用时，设置 `ATLAS_SOURCE` 为三个图谱所在文件夹，依次运行：

1. `Rscript scripts/cohorts.R`：生成 `site/data/cohorts/*.rds`、`src/data/cohorts.json` 和 `site/research/data/*_associations.csv.gz`。
2. `Rscript scripts/research.R` 与 `python3 -B scripts/publication-ui.py`：生成图表目录与研究页。
3. `python3 -B scripts/bundle.py`：写入 `site/app.json`。
4. 在 `src/` 中渲染界面到 `work/ui.html` 后运行 `python3 -B scripts/shell.py` 与 `python3 -B scripts/manifest.py`。

`01_预览.command` 的终端在本地查看期间需保持运行。发布到 GitHub Pages 后，不依赖这台电脑在线。
