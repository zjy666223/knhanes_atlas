"""Write the CHARLS and ELSA group tables that align both atlases with the KNHANES Science scheme.

Exposures map catalogue subdomains to (Science domain, group); phenotypes map variable IDs to
(Science domain, organ-system group). Run with ATLAS_SOURCE set; cohorts.R reads the tables.
"""
from pathlib import Path
import csv, gzip, json, os

SRC = Path(os.environ["ATLAS_SOURCE"])
OUT = Path(__file__).resolve().parent / "labels"
IN, BIO = "内部化学环境", "生物响应"

# Exposures: subdomain -> (Science domain, group). Domain changes are marked.
charls_exposures = {
    "居住与社区建成环境": ("生态系统", "Housing & built environment"),
    "居住建筑与基础设施": ("生态系统", "Housing & built environment"),
    "社区人口与设施可及性": ("生态系统", "Community facilities & access"),
    "主动烟草行为": ("生活方式", "Smoking"),
    "饮酒行为": ("生活方式", "Alcohol"),
    "体力活动": ("生活方式", "Activity & sleep"),
    "作息与睡眠行为": ("生活方式", "Activity & sleep"),
    **{k: ("生活方式", "Preventive care, health care use & treatment") for k in
       ["医疗预防与治疗行为", "预防检查行为", "健康与医疗行为", "医疗服务利用", "治疗与辅助器具使用"]},
    **{k: ("生活方式", "Other behaviors") for k in ["数字设备使用", "疫情防护行为", "饮食与营养摄入"]},
    **{k: ("社会", "Socioeconomic resources & social security") for k in
       ["经济资源/产权/社会保障", "家户经济", "个人经济", "住房财富与产权", "医疗保险", "养老保障", "社会保障",
        "劳动保障", "家庭保障", "社会经济", "家庭经济", "经济资源"]},
    "就业职业经历与养老制度": ("社会", "Work & employment"),
    "劳动时间与作息": ("社会", "Work & employment"),  # moved from Lifestyle (KNHANES: work hours under Social)
    "社区制度与社会经济背景": ("社会", "Community socioeconomic context"),
    **{k: ("社会", "Family structure & relationships") for k in
       ["家庭组成与关系", "家庭迁移与居住经历", "感知家庭关系质量", "家庭联系"]},
    "教育与社会经历": ("社会", "Education & early life"),
    "家庭社会历史": ("社会", "Education & early life"),
    **{k: ("社会", "Intergenerational support & care") for k in
       ["照护资源与支持", "代际资源交换", "家庭照护", "社会支持", "家庭支持"]},
    "疫情社会与服务环境": ("社会", "Pandemic social environment"),
    "疫情与家庭": ("社会", "Pandemic social environment"),
    **{k: ("社会", "Healthcare access") for k in ["医疗可及性与照护资源", "健康素养与医疗指导", "社区健康管理服务"]},
    "社会参与与网络": ("社会", "Social participation"),
    "物理化学/环境生物接触": ("物理化学环境", "Pollution, climate & disasters"),
    "感知空气环境": ("物理化学环境", "Pollution, climate & disasters"),
    **{k: ("生物响应", "Health background & infection contact") for k in
       ["亲属健康背景", "社区群体健康负担", "亲友感染背景", "既往健康经历", "主观生存预期"]},
}
elsa_exposures = {
    "居住与物理环境": ("生态系统", "Housing & built environment"),  # moved from Physical–chemical
    "居住环境": ("生态系统", "Housing & built environment"),  # moved from Social
    "自然环境与生态接触": ("生态系统", "Natural environment & nature contact"),
    **{k: ("生活方式", "Diet & nutrient intake") for k in ["营养摄入", "膳食摄入", "饮食模式与补充剂"]},
    **{k: ("生活方式", "Daily activities, leisure & travel") for k in
       ["日常行为与活动", "日常行为与时间", "时间利用与日常活动", "活动/饮酒与时间利用", "社会活动/休闲/膳食",
        "交通出行与休闲", "休闲与交通"]},
    "药物/治疗使用": ("生活方式", "Medications"),
    "药物与补充剂使用": ("生活方式", "Medications"),
    "药物暴露": ("生活方式", "Medications"),  # moved from Physical–chemical (KNHANES: medications under Lifestyle)
    "烟草与酒精": ("生活方式", "Smoking & alcohol"),
    "生命史烟草/活动/用药": ("生活方式", "Smoking & alcohol"),
    "身体活动与久坐": ("生活方式", "Activity & sitting"),
    "设备活动与睡眠行为": ("生活方式", "Activity & sitting"),
    "预防筛查行为": ("生活方式", "Preventive care & screening"),  # moved from Social
    "睡眠行为": ("生活方式", "Sleep"),
    **{k: ("社会", "Work, retirement & pensions") for k in
       ["职业与退休", "职业与养老", "经济与照护预期", "退休与经济预期", "职业与劳动", "职业与行业"]},
    **{k: ("社会", "Socioeconomic resources") for k in
       ["社会经济与物质资源", "住房与家庭物质资源", "金融金额", "收入资产", "IFS家庭与社会经济", "家庭构成与物质资源",
        "资产与住房财富", "家庭投资财富"]},
    **{k: ("社会", "Family relationships & social support") for k in ["家庭关系与社会支持", "婚姻与社会背景", "家庭与社会联系"]},
    **{k: ("社会", "Education & early-life environment") for k in
       ["教育与社会居住背景", "教育资质", "生命史早年环境", "生命史家庭与社会经历", "早年环境与家庭背景"]},
    **{k: ("社会", "Psychosocial stress & adversity") for k in
       ["社会压力与早年逆境", "社会压力与社会关系", "社会地位/家庭/邻里", "歧视与社会压力"]},
    **{k: ("社会", "Social participation") for k in
       ["社会参与与关系", "社会参与及家庭", "邻里可及性与社会互助", "宗教及冥想行为", "社会组织参与数"]},
    **{k: ("社会", "Care & informal help") for k in
       ["照护与服务", "照护与协助", "照护、社会参与与资源", "居住照护与保险", "居家照护", "非正式帮助"]},
}


def write(name, header, rows):
    with (OUT / name).open("w", newline="") as handle:
        w = csv.writer(handle, delimiter="\t", lineterminator="\n")
        w.writerow(header)
        w.writerows(rows)


write("charls_exposure_groups.tsv", ["subdomain", "science", "group"], [(k, *v) for k, v in charls_exposures.items()])
write("elsa_exposure_groups.tsv", ["subdomain", "science", "group"], [(k, *v) for k, v in elsa_exposures.items()])

# CHARLS phenotypes: catalogue domain + Chinese name -> (Science domain, group).
cl = SRC / "CHARLS纵向图谱/01_数据清洗/02_中间文件"
cat = {d["id"]: d for d in json.load(open(cl / "06_构念目录.json"))}
done = {c["id"]: c["new_top"] for c in json.load(open(cl / "08_科学终核.json"))["changed_science_only"]}
ids = []
with gzip.open(SRC / "CHARLS纵向图谱/04_多重检验校正/02_中间文件/03_主模型全部.csv.gz", "rt", encoding="utf-8") as handle:
    for r in csv.DictReader(handle):
        if r["model"] == "1" and r["status"] == "ok" and r["phenotype_id"] not in ids:
            ids.append(r["phenotype_id"])
by_name = {
    **{n: (IN, "Lipids") for n in ["非HDL胆固醇", "高密度脂蛋白胆固醇", "低密度脂蛋白胆固醇", "总胆固醇", "甘油三酯",
                                   "总胆固醇HDL比", "甘油三酯HDL比"]},
    **{n: (IN, "Kidney chemistry") for n in ["尿素氮", "肌酐", "尿酸"]},
    "血糖": (IN, "Blood glucose"),
    **{n: (BIO, "Anthropometry") for n in ["体质指数BMI", "身高", "膝高", "上臂长度", "腰围", "体重", "腰围身高比"]},
    **{n: (BIO, "Blood pressure & pulse") for n in ["舒张压", "收缩压", "静息脉率", "估计平均动脉压", "脉压"]},
    "最大呼气峰流速": (BIO, "Lung function"),
    **{n: (BIO, "Physical performance") for n in ["最大握力", "体重标准化握力", "左手最大握力", "右手最大握力", "五次坐站时间",
                                                 "半串联站立保持时间", "串联站立时间（30秒截顶）", "通常步行速度"]},
    **{n: (BIO, "Daily activity limitations & disability") for n in
       ["基本日常活动困难数", "工具性日常活动困难数", "九项活动困难数", "五类残疾数量"]},
    **{n: (BIO, "Blood & inflammation") for n in ["C反应蛋白", "红细胞压积", "血红蛋白", "平均红细胞体积", "血小板计数", "白细胞计数"]},
    "糖化血红蛋白": (BIO, "Glycemic indices"),
    "胱抑素C": (BIO, "Kidney function"),
    "抑郁症状CESD10": (BIO, "Mental health"),
    **{n: (BIO, "Health burden & ageing") for n in ["32项衰弱指数（协调版）", "十四类慢病数量", "十五共同部位疼痛数",
                                                   "需就医的跌倒次数", "KDM年龄加速（基线残差）"]},
}
rows = []
for i in ids:
    c = cat[i]
    name = c["name_cn"]
    top = done.get(i, c["science_top_category"])
    if name in by_name:
        science, group = by_name[name]
    elif c["domain"] in ("心理认知", "代理认知"):
        science, group = BIO, "Cognition"
    elif c["domain"] == "职业与养老":
        science, group = BIO, "Health burden & ageing"  # days off work because of illness
    else:
        raise SystemExit(f"CHARLS phenotype without a group: {i} {name} {c['domain']}")
    assert top == science, (i, name, top, science)
    rows.append((i, name, science, group))
write("charls_phenotype_groups.tsv", ["id", "name", "science", "group"], rows)
print(f"CHARLS phenotypes: {len(rows)}")

# ELSA phenotypes: catalogue subdomain (and name for glucose) -> (Science domain, group).
el = SRC / "ELISA纵向/01_数据清洗/02_中间文件/09_汇总表"
tested = []
with gzip.open(SRC / "ELISA纵向/04_多重检验校正/02_中间文件/M01_校正.csv.gz", "rt", encoding="utf-8") as handle:
    for r in csv.DictReader(handle):
        if r["status"] == "ok" and r["phenotype_id"] not in tested:
            tested.append(r["phenotype_id"])
with gzip.open(el / "最终表型.csv.gz", "rt", encoding="utf-8") as handle:
    fp = {r["id"]: r for r in csv.DictReader(handle)}
by_sub = {"血脂": (IN, "Lipids"), "内分泌": (IN, "Hormones"), "营养状态": (IN, "Nutrient biomarkers"),
          "人体测量": (BIO, "Anthropometry"), "血压心率": (BIO, "Blood pressure & pulse"), "肺功能": (BIO, "Lung function"),
          "身体功能": (BIO, "Physical performance"), "功能障碍": (BIO, "Daily activity limitations"),
          "炎症": (BIO, "Blood & inflammation"), "血细胞": (BIO, "Blood & inflammation"), "铁代谢": (BIO, "Iron status"),
          "认知": (BIO, "Cognition"), "心理": (BIO, "Mental health"), "疾病负担": (BIO, "Disease burden")}
rows = []
for i in tested:
    r = fp[i]
    if r["子域"] == "糖代谢":
        science, group = (IN, "Blood glucose") if r["变量"] == "空腹血糖" else (BIO, "Glycemic indices")
    else:
        science, group = by_sub[r["子域"]]
    rows.append((i, r["变量"], science, group))
write("elsa_phenotype_groups.tsv", ["id", "name", "science", "group"], rows)
print(f"ELSA phenotypes: {len(rows)}")
