"""Render the cross-cohort figure with the current atlas tests and harmonised effects."""
import csv
import gzip
import os
import re
import runpy
import shutil
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

root = Path(os.environ["ATLAS_SOURCE"]).resolve()
source = root / "多队列验证/图片/中间文件"
target = Path(__file__).resolve().parents[1] / "site/research/figures/Figure_Cross-cohort.pdf"

with TemporaryDirectory() as tmp:
    work = Path(tmp)
    mid = work / "多队列验证/图片/中间文件"
    mid.mkdir(parents=True)
    for name in ["analysis_2", "CHARLS纵向图谱", "ELISA纵向", "多队列验证/跨研究设计分析"]:
        (work / name).symlink_to(root / name, target_is_directory=True)
    extract = "01_提取数据.py"
    shutil.copyfile(source / extract, mid / extract)
    data = runpy.run_path(str(mid / extract))

    # Keep the harmonised effect scales and refresh the Korean pair-level BY tests.
    pairs = data["reg"].with_name("01_配对结果.csv.gz")
    with gzip.open(pairs, "rt", encoding="utf-8-sig") as f:
        current = {(r["exposure_id"], r["phenotype_id"]): r
                   for r in csv.DictReader(f) if r["status"] == "ok"}
    assert len(current) == data["kr"]["successful_pairs"]
    assert sum(float(r["p_BY"]) < 0.05 for r in current.values()) == data["kr"]["pair_BY"]
    tests = {}
    for r in data["read"](data["src"]):
        if r["co"] == "K" and r["design"] == "M2_all":
            test = current[r["exposure_id"], r["phenotype_id"]]
            assert int(test["n"]) == int(r["n"])
            assert abs(float(test["overall_p"]) - float(r["overall_p"])) < 1e-12
            tests[data["exposures"][r["ex"]], r["phen"]] = test["p_BY"]
    for row in data["rows"]:
        if row[3] == "KNHANES":
            row[8] = tests.pop((row[0], row[1]))
    assert not tests
    data["write"]("02_三队列配对结果.csv", "exposure phenotype system cohort model beta ci_low ci_high by_q n", data["rows"])

    plot = (source / "04_绘图.R").read_text()
    plot, changes = re.subn(r"^base <- .+$", "base <- getwd()", plot, flags=re.M)
    assert changes == 1
    subprocess.run(["Rscript", "--vanilla", "-"], cwd=mid.parent, text=True, input=plot, check=True)
    pdf = mid.parent / "Figure_多队列重复关联.pdf"
    png = subprocess.check_output(["pdftocairo", "-singlefile", "-scale-to", "2200", "-png", pdf, "-"])
    shutil.copyfile(pdf, target)
    target.with_suffix(".png").write_bytes(png)
