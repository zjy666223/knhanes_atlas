# knhanes_atlas

KNHANES（横断面）、CHARLS 与 ELSA（纵向）暴露—表型关联在线交互图谱。保留原 Shiny 界面，用浏览器运行 R，无需 R 服务器。页面顶部可切换队列。

**网站：** https://zjy666223.github.io/knhanes_atlas/

**仓库：** https://github.com/zjy666223/knhanes_atlas

## 打开查看

双击 `01_预览.command`，或在本地服务运行时打开：

http://127.0.0.1:8848/knhanes_atlas/

首页、研究流程图和文件下载先显示，R 交互功能在后台启动。加载完成时保持当前阅读位置；提前选择栏目，会在准备好后自动打开。交互启动时间取决于访问者的网速和电脑。

启动程序包从约 99 MiB 精简到 53 MiB（49 个包）；各队列在首次选择时加载。首次启动不再刷新整页，更新通过构建标识获取新版应用，同时复用浏览器中的运行环境缓存。

运行文件在后台每次下载 4 个，并保存在浏览器缓存中。更新运行环境时只清理本站旧缓存；程序包清单单独刷新，避免继续读取旧版依赖。浏览器无法保存缓存时仍可通过网络加载。

本次 GitHub Pages 实测：首页约 2.3 秒显示，首次交互约 44 秒可用，缓存后约 12 秒。加载期间可阅读研究内容或直接下载文件；结果来自本次浏览器测试，具体速度随网络和设备变化。

## 当前内容

三库主模型共 118,727 对、159,405 个系数。每个队列分别对有效配对的整体检验和各回归系数的检验做 BY 和 Bonferroni 校正。

|队列|暴露|表型|配对|系数|BY 显著配对|Bonferroni 显著配对|
|---|---:|---:|---:|---:|---:|---:|
|KNHANES|509|177|47,721|62,829|9,527|4,860|
|CHARLS|324|94|21,234|28,478|582|242|
|ELSA|985|85|49,772|68,098|2,029|1,013|

网站工作簿包含 Table 1 和 S1–S13 的三库展示数据。S1 每行对应一个回归系数，`p`、`BY_q`、`bonferroni_p` 对应本行系数，`pair_p`、`pair_BY_q`、`pair_bonferroni_p` 对应整项暴露与表型的配对检验。多分类暴露的同一配对可出现多行。变量分组与 S2、S3 一致。

扩展图 5、补图 6 和 S13 保留存档。主图 1 和扩展图 1 中的效应振动部分沿用原结果。

## 文件位置

- `site/`：待发布的网站，约 328 MiB，包含 R 运行环境、研究结果及程序包；此大小不等于首次下载量。上一版包文件暂留供旧页面访问，启动清单只包含当前需要的包。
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

在 R（含项目绘图依赖）、Python 3 与 Poppler 可用时，设置 `ATLAS_SOURCE` 为三个图谱及投稿图片所在目录，执行 `./02_构建.command`。各步骤如下：

1. `Rscript scripts/cohorts.R`：生成 `site/data/cohorts/*.rds`、`src/data/cohorts.json` 和 `site/research/data/*_associations.csv.gz`。
2. `Rscript scripts/variable_map.R` 更新变量地图。`python3 -B scripts/cross_figure.py`、`python3 -B scripts/figures.py` 生成跨队列图并同步投稿图。
3. `Rscript scripts/research.R` 与 `python3 -B scripts/publication-ui.py` 生成下载表、图表目录与研究页。
4. `python3 -B scripts/bundle.py`：写入 `site/app.json`。
5. 在 `src/` 中渲染界面到 `work/ui.html` 后运行 `python3 -B scripts/shell.py` 与 `python3 -B scripts/manifest.py`。

`01_预览.command` 的终端在本地查看期间需保持运行。发布到 GitHub Pages 后，不依赖这台电脑在线。
