# English names for the CHARLS and ELSA atlas categories (one-to-one with the atlas catalogues).
category_en <- c(
  # CHARLS exposures
  '个人经济'='Personal finances', '代际支持'='Intergenerational support', '住房与房产'='Housing and property',
  '住房环境'='Housing environment', '住房设施'='Housing facilities', '住院医疗'='Inpatient care',
  '体力活动'='Physical activity', '健康检查'='Health check-ups', '健康行为与健康状态'='Health behaviours and status',
  '养老保障'='Pension security', '医疗保险'='Health insurance', '医疗保障'='Medical security',
  '医疗利用'='Health care use', '口腔'='Oral health', '地理环境'='Geographic environment',
  '室内环境'='Indoor environment', '家庭保障'='Family security', '家庭历史'='Family history',
  '家庭支持'='Family support', '家庭照护'='Family caregiving', '家庭经济'='Family economy',
  '家庭结构'='Family structure', '家庭联系'='Family contact', '家庭迁移'='Family migration',
  '家户经济'='Household economy', '居住环境'='Living environment', '心理特征'='Psychological traits',
  '心理认知'='Mental health and cognition', '感官'='Sensory function', '教育社会经历'='Education and social experience',
  '数字生活'='Digital life', '治疗与用药'='Treatment and medication', '烟草'='Tobacco',
  '照护支持'='Care support', '疫情与家庭'='Pandemic and family', '疫情经历'='Pandemic experience',
  '疫情行为'='Pandemic behaviour', '睡眠'='Sleep', '社会保障'='Social security', '社会支持'='Social support',
  '社会活动'='Social activities', '社会经济'='Socioeconomic status', '社区环境'='Community environment',
  '经济资源'='Economic resources', '职业与养老'='Work and pension', '职业劳动'='Work and labour',
  '自我治疗'='Self-treatment', '长期照护'='Long-term care', '门诊医疗'='Outpatient care', '饮酒'='Alcohol', '饮食'='Diet',
  # CHARLS phenotypes
  '代理认知'='Proxy-reported cognition', '代谢生理'='Metabolic physiology', '体格测量'='Anthropometry',
  '体能'='Physical performance', '健康负担'='Health burden', '外伤'='Injury', '总体健康'='General health',
  '血液生化'='Blood biochemistry', '血脂代谢'='Lipid metabolism', '身体功能'='Physical function',
  # ELSA exposures
  'IFS家庭与社会经济'='IFS household and socioeconomic', '交通出行与休闲'='Transport and leisure',
  '休闲与交通'='Leisure and transport', '住房与家庭物质资源'='Housing and household resources',
  '婚姻与社会背景'='Marriage and social background', '宗教及冥想行为'='Religion and meditation',
  '家庭与社会联系'='Family and social connections', '家庭关系与社会支持'='Family relations and social support',
  '家庭投资财富'='Household investment wealth', '家庭构成与物质资源'='Household composition and resources',
  '居住与物理环境'='Residence and physical environment', '居住照护与保险'='Residential care and insurance',
  '居家照护'='Home care', '收入资产'='Income and assets', '教育与社会居住背景'='Education and residential background',
  '教育资质'='Educational qualifications', '日常行为与时间'='Daily behaviour and time',
  '日常行为与活动'='Daily behaviour and activities', '早年环境与家庭背景'='Early-life environment and family background',
  '时间利用与日常活动'='Time use and daily activities', '歧视与社会压力'='Discrimination and social stress',
  '活动/饮酒与时间利用'='Activity, alcohol and time use', '烟草与酒精'='Tobacco and alcohol',
  '照护、社会参与与资源'='Care, social participation and resources', '照护与协助'='Care and assistance',
  '照护与服务'='Care and services', '生命史家庭与社会经历'='Life-history family and social experience',
  '生命史早年环境'='Life-history early environment', '生命史烟草/活动/用药'='Life-history tobacco, activity and medication',
  '睡眠行为'='Sleep behaviour', '社会压力与早年逆境'='Social stress and early adversity',
  '社会压力与社会关系'='Social stress and relationships', '社会参与与关系'='Social participation and relationships',
  '社会参与及家庭'='Social participation and family', '社会地位/家庭/邻里'='Social status, family and neighbourhood',
  '社会活动/休闲/膳食'='Social activity, leisure and diet', '社会组织参与数'='Number of social organisations',
  '社会经济与物质资源'='Socioeconomic and material resources', '经济与照护预期'='Economic and care expectations',
  '职业与劳动'='Occupation and labour', '职业与行业'='Occupation and industry', '职业与退休'='Work and retirement',
  '膳食摄入'='Dietary intake', '自然环境与生态接触'='Natural environment and nature contact',
  '药物/治疗使用'='Medication and treatment use', '药物与补充剂使用'='Medication and supplement use',
  '药物暴露'='Medication exposure', '营养摄入'='Nutrient intake', '设备活动与睡眠行为'='Device-measured activity and sleep',
  '资产与住房财富'='Assets and housing wealth', '身体活动与久坐'='Physical activity and sedentary behaviour',
  '退休与经济预期'='Retirement and economic expectations', '邻里可及性与社会互助'='Neighbourhood access and mutual aid',
  '金融金额'='Financial amounts', '非正式帮助'='Informal help', '预防筛查行为'='Preventive screening',
  '饮食模式与补充剂'='Dietary patterns and supplements',
  # ELSA phenotypes
  '人体测量'='Anthropometric measures', '内分泌'='Endocrine', '功能障碍'='Functional limitation', '心理'='Mental health',
  '炎症'='Inflammation', '疾病负担'='Disease burden', '糖代谢'='Glucose metabolism', '肺功能'='Lung function',
  '营养状态'='Nutritional status', '血压心率'='Blood pressure and heart rate', '血细胞'='Blood cells', '血脂'='Blood lipids',
  '认知'='Cognition', '铁代谢'='Iron metabolism', '听觉功能'='Hearing', '睡眠生理'='Sleep physiology',
  # top-level domains used when no subdomain is recorded
  '社会'='Social', '生活方式'='Lifestyle', '物理化学环境'='Physical and chemical environment', '生态系统'='Ecosystem', '生物响应'='Biological response')
stopifnot(!anyDuplicated(names(category_en)))
# Exposome domains of Vermeulen et al., Science 2020 (names as in the KNHANES atlas).
science_en <- c('社会环境'='Social', '社会'='Social', '生活方式'='Lifestyle', '生态系统'='Ecosystems', '物理化学环境'='Physical\u2013chemical',
  '内部化学环境'='Internal chemical environment', '生物响应'='Biological exposure and response')
to_science <- function(x) { y <- unname(science_en[x]); stopifnot(!anyNA(y)); y }
to_en <- function(x) { y <- unname(category_en[x]); stopifnot(!anyNA(y)); y }
# Groups (二级分组) of the CHARLS and ELSA regression screening workbooks.
group_en <- c(
  '环境污染、气候与灾害'='Pollution, climate & disasters', '居住与建成环境'='Housing & built environment',
  '社区设施与可及性'='Community facilities & access', '主动吸烟'='Smoking', '其他健康行为'='Other behaviors',
  '身体活动与睡眠'='Activity & sleep', '预防保健、就医与治疗'='Preventive care, health care use & treatment',
  '饮酒'='Alcohol', '饮食与营养'='Diet & nutrition', '代际支持与照护'='Intergenerational support & care',
  '医疗可及性'='Healthcare access', '家庭结构与关系'='Family structure & relationships',
  '教育与早年经历'='Education & early life', '社会关系与压力'='Social relationships & stress',
  '社会参与'='Social participation', '社会经济资源与保障'='Socioeconomic resources & social security',
  '社区社会经济环境'='Community socioeconomic context', '职业与就业'='Work & employment',
  '代谢与营养'='Metabolism & nutrition', '生化代谢指标'='Blood biochemistry', '血液与炎症'='Blood & inflammation',
  '血液与炎症指标'='Blood & inflammation', '人体测量'='Anthropometry', '人体测量与血压'='Anthropometry & blood pressure',
  '代谢生理状态'='Metabolic physiology', '伤害与跌倒'='Injury & falls', '呼吸功能'='Lung function',
  '工作能力'='Work capacity', '循环生理状态'='Circulatory physiology', '心肺与循环'='Cardiorespiratory & circulation',
  '疾病负担'='Disease burden', '综合健康指标'='Composite health indices', '认知与心理'='Cognition & mental health',
  '认知与情绪'='Cognition & mood', '身体功能'='Physical function', '身体功能与日常活动'='Physical function & daily activities')
to_group <- function(x) { y <- unname(group_en[x]); stopifnot(!anyNA(y)); y }
group_en <- c(group_en, '其他身体功能'='Other physical function','口腔健康'='Oral health','基本日常活动（ADL）'='Activities of daily living','工具性活动（IADL）'='Instrumental activities of daily living','总体健康'='General health','感官功能'='Sensory function','慢病分项'='Chronic conditions','残疾分项'='Disabilities','活动能力分项'='Mobility','疼痛部位与程度'='Pain location and severity','跌倒与骨折'='Falls and fractures','其他疾病史'='Other medical history','跌倒与损伤'='Falls and injuries','疼痛'='Pain','自评健康'='Self-rated health')

# Additional S2/S3 group names.
group_en <- c(group_en, '住房与居住环境'='Housing', '膳食摄入'='Diet', '身体活动与久坐'='Activity & sitting',
  '睡眠'='Sleep', '预防保健'='Preventive care', '其他行为'='Other behaviors', '社会经济状况'='Socioeconomic status',
  '工作与就业'='Work & employment', '社会关系与心理社会压力'='Social relationships & psychosocial stress',
  '膳食补充剂'='Supplements', '肾功能生化指标'='Kidney chemistry', '血脂'='Lipids', '葡萄糖与胰岛素'='Glucose & insulin',
  '体格与肌力'='Body size & strength', '血压与脉搏'='Blood pressure & pulse', '肺功能'='Lung function',
  '血糖指标'='Glycemic indices', '肾功能与尿液'='Kidney & urine', '心理健康'='Mental health',
  '认知功能'='Cognition', '激素'='Hormones', '维生素D状态'='Vitamin D status', '铁状态'='Iron status')
