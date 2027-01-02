"""Sync the public submission figures. Requires Poppler and ATLAS_SOURCE."""
from hashlib import sha256
from pathlib import Path
import json
import os
import re
import subprocess

SITE = Path(__file__).resolve().parents[1] / "site/research"
SOURCE = Path(os.environ["ATLAS_SOURCE"])
CATALOG = SITE / "publications.json"
PNG = b"\x89PNG\r\n\x1a\n"
VOE = "The vibration-of-effects panel retains the earlier estimates."

# Only public figure exports are eligible for publication.
FIGURES = {
    "figure-1": ("Study design and analytical workflow", VOE),
    "figure-2": ("Exposure–phenotype associations by category",
                 "Counts refer to regression coefficients. Categorical exposures can contribute multiple contrasts."),
    "figure-3": ("Atlas of adjusted exposure–phenotype coefficients", ""),
    "figure-4": ("Variance explained by single and multiple exposures",
                 "Incremental R² measures the gain in explained variance over the covariate-only model."),
    "figure-5": ("Correlation networks of exposures associated with BMI or HbA1c",
                 "For each phenotype, the ten Bonferroni-significant exposures with the highest incremental R² were selected. Ribbons show partial correlations between exposures."),
    "extended-1": ("Atlas construction and statistical analysis", VOE),
    "extended-2": ("Correlations between exposure and phenotype association profiles", ""),
    "extended-3": ("Annual recurrence of exposure–phenotype associations",
                   "Recurrence counts survey years with nominal P < 0.05 among years with an estimable coefficient."),
    "extended-4": ("Age-dependent associations", "Exposure effects at ages 40 and 70 are compared using exposure-by-age interaction models."),
    "extended-6": ("Sensitivity of association estimates to covariate adjustment", ""),
    "extended-7": ("Incremental variance explained by exposures and polygenic scores",
                   "The comparison uses exposure models in KNHANES and polygenic scores in UK Biobank."),
    "extended-8": ("Agreement between dietary and biomarker associations", ""),
    "extended-9": ("Correlations between exposures associated with FEV₁",
                   "The 20 exposures were selected by incremental R² among Bonferroni-significant associations with FEV₁. Ribbons show Bonferroni-significant partial correlations with |r| > 0.25 between exposures."),
    "supplementary-1": ("Demographic composition of annual survey samples", ""),
    "supplementary-2": ("Distributions of association P values by exposure and phenotype category", ""),
    "supplementary-3": ("Exposure associations and shared profiles for glycated haemoglobin", ""),
    "supplementary-4": ("Between-year heterogeneity by exposure category", ""),
    "supplementary-5": ("Differences between fully and minimally adjusted coefficients", ""),
}


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def render(path):
    image = subprocess.check_output(["pdftocairo", "-singlefile", "-scale-to", "2200", "-png", path, "-"])
    if not image.startswith(PNG):
        raise ValueError(f"Invalid preview for {path.name}")
    return image


def check_public(path, data):
    if path.suffix == ".pdf":
        text = subprocess.check_output(["pdftotext", path, "-"])
        if not data.startswith(b"%PDF-") or re.search("orthop|wuhan|骨科", text.decode(), re.I):
            raise ValueError(f"Check cohort and format of {path.name}")
        data += text
    elif not data.startswith(PNG):
        raise ValueError(f"Invalid PNG: {path.name}")
    if re.search(rb"/Volumes/|/Users/|/EmbeddedFiles\b|person_id\b|patient_id\b", data, re.I):
        raise ValueError(f"Check for private data in {path.name}")


def main():
    exports = SOURCE / "投稿所需的图片"
    public = SITE / "figures"
    items = {}
    for key, (title, note) in FIGURES.items():
        group, number = key.split("-")
        prefix, label, category = {
            "figure": ("Figure", "Figure", "Main figures"),
            "extended": ("Figure Extended", "Extended Data Figure", "Extended Data figures"),
            "supplementary": ("Figure Supplementary", "Supplementary Figure", "Supplementary figures"),
        }[group]
        filename = f"{prefix} {number}" + (".png" if key == "figure-1" else ".pdf")
        path = exports / filename
        destination = public / filename.replace(" ", "_")
        preview = destination.with_suffix(".png")
        data = path.read_bytes()
        check_public(path, data)
        if not destination.exists() or destination.read_bytes() != data or not preview.exists():
            image = render(path) if path.suffix == ".pdf" else data
            destination.write_bytes(data)
            if destination != preview:
                preview.write_bytes(image)
        items[key] = dict(id=key, group=category, kind="figure", label=f"{label} {number}",
                          title=title, legend=[note] if note else [],
                          file=destination.relative_to(SITE).as_posix(), preview=preview.relative_to(SITE).as_posix(),
                          source_file=filename, sha256=digest(destination), preview_sha256=digest(preview))

    # cross_figure.py prepares both cross-cohort files.
    catalog = json.loads(CATALOG.read_text())
    old = {f["id"]: f for f in catalog["figures"]}
    cross = old["cross-cohort-1"]
    pdf = SITE / cross["file"]
    summary = SOURCE / "analysis_2/04_加权线性回归/回归中间文件/03_结果/08_主模型汇总.json"
    stats = json.loads(summary.read_text())
    expected = f"{stats['pair_BY']:,} / {stats['successful_pairs']:,}"
    if expected not in subprocess.check_output(["pdftotext", "-layout", pdf, "-"], text=True):
        raise ValueError("Run scripts/cross_figure.py before refreshing the catalog")
    check_public(pdf, pdf.read_bytes())
    cross.update(title="Replication of exposure–phenotype associations across KNHANES, CHARLS and ELSA",
                 legend=["Panel a shows BY-significant pairs in each model. The cross-cohort comparison uses longitudinal models without baseline phenotype adjustment."],
                 sha256=digest(pdf), preview_sha256=digest(SITE / cross["preview"]))

    # Keep the archived figures and insert Extended Data Figure 9 once.
    figures = []
    for f in old.values():
        if f["id"] != "extended-9":
            figures.append(items.get(f["id"], f))
        if f["id"] == "extended-8":
            figures.append(items["extended-9"])
    if not set(items).issubset(f["id"] for f in figures):
        raise ValueError("Missing figure in publication catalog")
    catalog["figures"] = figures
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n")
    print(f"{len(items)} submission figures checked. {len(figures)} figures in the catalog.")


if __name__ == "__main__":
    main()
