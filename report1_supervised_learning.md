---
output:
  pdf_document:
    latex_engine: xelatex
    number_sections: false
    fig_caption: yes
header-includes:
  - \usepackage{float}
  - \makeatletter
  - \def\fps@figure{H}
  - \makeatother
---

\begin{center}
  {\LARGE \textbf{Report 1 — Supervised Learning}} \\[0.5em]
  {\large \textit{Predicting Immigration Restrictionism in Europe}} \\[1.5em]
  {\large European Social Survey, Round 11 (2023/24) \\ Course: Statistical Learning (Prof. Silvia Salini) \\ University of Milan} \\[1em]
  {\large June 18, 2026}
\end{center}

\vspace{1.5em}

## Abstract

This report applies supervised classification methods to predict which European respondents hold restrictive immigration attitudes, using data from the European Social Survey Round 11 (ESS R11), collected across 30 countries in 2023/24. The binary outcome — *restrictionist* vs. *permissive* — is derived from a composite of three items measuring preferred immigration levels. Four models are estimated in sequence: logistic regression (with and without country fixed effects), Linear Discriminant Analysis (LDA), Random Forest, and Gradient Boosting (GBM). The central finding is that country of residence is by far the strongest single predictor of restrictionism, contributing an AUC gain of 5% over individual-level predictors alone. Among individual-level factors, EU attachment, left-right political position, and education level drive the largest effects. The best-performing model, GBM, achieves an AUC of 80.5%, confirmed by 10-fold cross-validation (mean AUC = 0.802, 95% CI: [0.781, 0.823]).

---

## 1. Problem Statement and Dataset Description

Immigration policy is among the most contested political issues in contemporary Europe. Yet survey data consistently show that attitudes toward immigration vary enormously — both across countries and across individuals within the same country. The core question this report addresses is:

> **Can we predict who holds restrictive immigration attitudes from their socioeconomic profile, political values, and national context — and how much does the country someone lives in explain this variation?**

This is not a trivial question. If country of residence explains most of the variance, then immigration attitudes are primarily a structural phenomenon — shaped by national context, institutional settings, and political culture — and individual-level predictors tell only part of the story. If individual characteristics dominate, then restrictionism is better understood as a function of personal traits, values, and economic circumstances.

### Dataset

The data come from the **European Social Survey, Round 11** (ESS R11, edition 04_1), a rigorous, probability-sampled cross-sectional survey conducted between 2022 and 2024 across 30 European countries. The raw dataset contains 50,116 individual respondents and 691 variables. ESS R11 uses strict probability sampling with face-to-face interviews, ensuring that each row represents an independent observation — the iid assumption required for the methods applied here.

**Target variable.** Three items measure preferred immigration levels:
- `imsmetn` — allow many/few immigrants of the same ethnic background as the majority (1=many, 4=none)
- `imdfetn` — allow many/few immigrants of a different ethnic background (1=many, 4=none)
- `impcntr` — allow many/few immigrants from poorer countries outside Europe (1=many, 4=none)

These were averaged into a composite restrictionism score. The binary target was formed by splitting at the median (threshold = 2.0): respondents scoring above the median are labelled **restrictionist** (1), those at or below are labelled **permissive** (0). After applying ESS-specific missing data codes and listwise deletion on incomplete predictor records, the analytical sample contains **37,318 respondents** with a near-perfect class balance of 51.8% permissive vs. 48.2% restrictionist.

**Predictors.** Twenty-one predictors spanning six thematic blocks:

| Block | Variables |
|---|---|
| Demographics | `agea` (age), `gndr` (gender), `eisced` (education, ES-ISCED 1–7), `domicil` (urbanisation 1–5) |
| Economic position | `hincfel` (subjective income adequacy), `pdwrk` (in paid work), `uempla` (unemployed) |
| Political values | `lrscale` (left-right 0–10), `polintr` (political interest), `gincdif` (govt. reduce inequality) |
| Institutional trust | `trstplt` (trust in politicians), `trstprl` (trust in parliament), `stfgov` (satisfaction with govt.) |
| EU attachment | `euftf` (EU unification support, 0–10) |
| Social trust & religion | `ppltrst` (interpersonal trust), `pplfair` (fairness of people), `rlgblg` (belongs to religion), `rlgatnd` (religious attendance) |
| Migration background | `brncntr` (born in country) |
| Internet use | `netusoft` (internet frequency, 1–5) |
| Country | `cntry` (30-level factor, reference = Italy) |

---

## 2. Key Findings

1. **Country of residence is the single strongest predictor of immigration restrictionism.** Adding 29 country dummy variables to the logistic regression raises AUC from 0.730 to 0.784 — a gain of 0.054. No individual-level variable comes close to matching the discriminative power of simply knowing where a respondent lives.

2. **The Europe-wide restrictionism gap is enormous: Hungary (89.6%) vs. Sweden (14.6%).** Across 30 countries, the share of respondents classified as restrictionist ranges by a factor of six. This gradient maps broadly onto an East–West axis, though with significant within-region variation.

3. **EU attachment (`euftf`) and left-right position (`lrscale`) are the two strongest individual-level predictors.** Eurosceptics and right-wing respondents are substantially more likely to be restrictionist, even after controlling for all other factors including country of residence.

4. **Education has a consistent, monotonic negative relationship with restrictionism.** Moving from below lower-secondary education to postgraduate level is associated with a roughly 30-percentage-point drop in the restrictionism rate, making it the most powerful demographic predictor.

5. **The GBM model achieves AUC = 0.805 and is robust across alternative target definitions.** Refitting on an alternative impact-based battery (`imbgeco`, `imueclt`, `imwbcnt`) yields AUC = 0.823, and 10-fold CV confirms the primary estimate (mean AUC = 0.802, SD = 0.011), demonstrating that the predictive structure is not an artefact of how the target was constructed.

---

## 3. Analysis with Commentary

### 3.1 Exploratory Data Analysis

#### 3.1.1 Restrictionism Rate by Country

The most immediate finding from the data requires no modelling at all. Figure 1 ranks all 30 countries by the share of respondents classified as restrictionist.

![Figure 1 — Immigration Restrictionism Rate by Country](Plots/supervised_p1_country_rates.png)
*Figure 1. Each bar shows the proportion of respondents in that country classified as restrictionist (composite score above median). The dashed line marks the 50% threshold. Countries are ordered from most permissive (Sweden, 14.6%) to most restrictive (Hungary, 89.6%). ESS Round 11, N = 37,318 complete cases.*

The range is striking. Sweden and Norway sit below 20%; Hungary and Cyprus exceed 80%. Italy, the reference country for this analysis, sits at 47.3% — slightly below the European average, meaningfully more permissive than Hungary, Slovakia, and Greece, but more restrictive than Germany, France, and the Nordic countries. This cross-national heterogeneity is the visual premise for the entire modelling strategy: any model that ignores country of residence is missing the most powerful structuring variable in the data.

The country ordering does not perfectly reproduce the standard East–West political geography. Finland (49.9%) and Austria (62.4%) are more restrictive than Portugal (43.1%) or Croatia (44.5%), and Israel (70.3%) sits higher than most Eastern European countries in the sample. These deviations from naive geographic expectations are precisely what makes the formal modelling interesting.

\newpage

#### 3.1.2 Restrictionism Rate by Education Level

Figure 2 shows how restrictionism varies across the seven levels of the harmonised ES-ISCED education scale.

![Figure 2 — Restrictionism Rate by Education Level](Plots/supervised_p2_education_rates.png)
*Figure 2. Bars show the restrictionism rate at each level of the ES-ISCED scale, from below lower-secondary (level 1) to postgraduate (level 7). Sample sizes are annotated above each bar. ESS Round 11, N = 37,318.*

The gradient is monotonic and steep. Respondents with below-lower-secondary education show a restrictionism rate around 65–70%, while those with postgraduate qualifications are below 35%. This is not a ceiling effect or artefact of small samples — each education category contains thousands of respondents. The relationship survives controls for country (see Section 3.2), confirming that education is an individual-level predictor in its own right, not simply a proxy for living in a more educated, more permissive country.

\newpage

#### 3.1.3 Restrictionism Rate by Left–Right Self-Placement

Figure 3 plots the restrictionism rate across the 0–10 left-right scale.

![Figure 3 — Restrictionism Rate by Left-Right Political Self-Placement](Plots/supervised_p3_leftright_rates.png)
*Figure 3. Each point represents all respondents at that value of the left-right self-placement scale. Point size encodes the number of respondents. The shaded band shows a LOESS smooth with 95% confidence interval. Note: 14.9% of respondents did not answer this item and are excluded. ESS Round 11.*

While the overall relationship is positive and strong, the plot reveals fascinating non-monotonicities at both extremes of the political spectrum. At the far left (scale value 0), the restrictionism rate is unexpectedly high at approximately 42%, which is significantly higher than the rates for moderate-left respondents at value 2 (32%) and value 3 (33%). This U-shaped pattern at the left end indicates that radical-left self-placement is associated with higher restrictionist attitudes than center-left positions, likely reflecting concerns about labor market protection or welfare chauvinism. From value 3 onwards, restrictionism rises monotonically and steeply, peaking at value 9 at just over 70%. Interestingly, at the extreme right (value 10), the rate dips slightly to around 68%, suggesting a saturation effect or a slight divergence in attitudes among the most extreme right-wing respondents, although it remains far higher than the sample average. The LOESS smooth captures this overall non-linear, S-shaped progression, highlighting that the relationship is steepest in the transition from the center-left to the center-right.

\newpage

#### 3.1.4 Missing Data

Figure 4 maps the share of missing observations per predictor before listwise deletion.

![Figure 4 — Missing Data by Predictor Variable](Plots/supervised_p4_missingness.png)
*Figure 4. Percentage of all 50,116 respondents with missing values on each predictor, after ESS-specific refusal and don't-know codes are recoded to NA. Variables with zero missingness are omitted. ESS Round 11.*

Left-right scale (`lrscale`) has the highest missingness at 14.9%, followed by EU unification support (`euftf`) at 7.6%. Missingness is non-negligible but not catastrophic: after listwise deletion across all predictors simultaneously, 37,318 respondents (74.5%) remain, with class balance essentially unchanged. Imputation was not applied here; the omission is defensible given the large retained sample, and listwise deletion is conservative — it biases results toward the null if missing values are non-random in ways that correlate with outcome.

---

### 3.2 Model 1: Logistic Regression

Logistic regression provides the interpretable baseline. Two variants were fitted:

- **Model A** — all individual-level predictors, no country fixed effects
- **Model B** — all individual-level predictors plus 29 country dummies (reference = Italy)

Both models were estimated on 80% of the data (N = 29,856 training observations) and evaluated on the held-out 20% (N = 7,462). Predicted probabilities were converted to ROC curves and summarised by AUC.

| Model | AUC |
|---|---|
| Logistic A — no country | 0.730 |
| Logistic B — with country | 0.784 |
| **AUC gain from adding country** | **+0.054** |

Figure 5 plots both ROC curves.

![Figure 5 — ROC Curves: Logistic Regression With and Without Country Fixed Effects](Plots/supervised_p5_roc_logistic_comparison.png)
*Figure 5. ROC curves for Logistic A (no country, blue) and Logistic B (with country, red). The dashed diagonal represents a random classifier. AUCs are shown in the legend. ESS Round 11 test set, N = 7,462.*

An AUC of 0.730 is already solid discrimination for a social survey dataset — the model without country correctly ranks a randomly chosen restrictionist above a randomly chosen permissive respondent 73% of the time. Adding country raises this to 78.4%. The 5.4-percentage-point AUC gain is the direct empirical answer to the research question: **a substantial share of the predictable variance in immigration attitudes is explained not by who the respondent is, but by where they live.** At the same time, the individual-level model is far from random, confirming that personal characteristics independently predict attitudes.

#### Interpreting the Logistic B Coefficients

Table 1 shows the individual-level coefficients from Model B, ordered by absolute magnitude.

**Table 1. Model B Individual-Level Coefficients (non-country)**

| Variable | Estimate | Std. Error | z | p-value |
|---|---|---|---|---|
| `brncntr2` (not born in country) | −0.388 | 0.053 | −7.30 | <0.001 |
| `lrscale` (right-wing) | +0.158 | 0.006 | +24.49 | <0.001 |
| `euftf` (pro-EU unification) | −0.151 | 0.005 | −27.79 | <0.001 |
| `pdwrk1` (in paid work) | +0.136 | 0.032 | +4.23 | <0.001 |
| `eisced` (education) | −0.114 | 0.009 | −12.80 | <0.001 |
| `hincfel` (income feeling inadequate) | +0.109 | 0.019 | +5.73 | <0.001 |
| `gndr2` (female) | −0.103 | 0.028 | −3.73 | <0.001 |
| `polintr` (political interest) | +0.095 | 0.017 | +5.67 | <0.001 |
| `gincdif` (support govt. redistribution) | +0.080 | 0.014 | +5.68 | <0.001 |
| `rlgblg2` (does not belong to religion) | −0.071 | 0.034 | −2.10 | 0.036 |
| `netusoft` (internet frequency) | −0.057 | 0.012 | −4.62 | <0.001 |
| `domicil` (more rural) | +0.054 | 0.012 | +4.67 | <0.001 |
| `ppltrst` (social trust) | −0.048 | 0.007 | −6.55 | <0.001 |
| `trstprl` (parliament trust) | −0.032 | 0.008 | −3.82 | <0.001 |
| `pplfair` (people are fair) | −0.031 | 0.008 | −3.99 | <0.001 |
| `trstplt` (politician trust) | −0.030 | 0.009 | −3.29 | <0.001 |
| `agea` (older) | +0.013 | 0.001 | +14.18 | <0.001 |
| `rlgatnd` (religious attendance) | −0.017 | 0.011 | −1.50 | 0.133 |
| `uempla1` (unemployed) | −0.126 | 0.082 | −1.54 | 0.123 |
| `stfgov` (govt. satisfaction) | +0.010 | 0.007 | +1.37 | 0.172 |

All coefficients are on the log-odds scale. Three variables are not statistically significant at the 5% level: unemployment (`uempla`), government satisfaction (`stfgov`), and religious attendance (`rlgatnd`). The remaining 17 predictors are significant and interpretable:

- **`euftf`** (−0.151): Every additional point on the EU unification support scale decreases the log-odds of being restrictionist by 0.151. This is the largest individual-level coefficient by z-value (|z| = 27.8), reflecting the strong alignment between Euroscepticism and immigration restrictionism.
- **`lrscale`** (+0.158): Each step rightward on the political scale increases log-odds by 0.158. Moving from position 0 to position 10 corresponds to a change in predicted log-odds of 1.58 — a very large effect.
- **`eisced`** (−0.114): Each additional level of education reduces log-odds by 0.114. A university graduate (level 6) vs. someone with below-lower-secondary education (level 1) is 0.57 log-odds less likely to be restrictionist, holding everything else constant.
- **`brncntr2`** (−0.388): Respondents who were not born in the survey country are substantially less likely to be restrictionist — the largest single-variable effect in the table.
- **`agea`** (+0.013): Small per-year effect, but statistically very strong (z = 14.2), reflecting the well-established pattern that older respondents hold more restrictive views.

Table 2 shows the country dummy coefficients relative to Italy. Positive coefficients indicate countries more restrictive than Italy; negative coefficients indicate more permissive ones.

**Table 2. Model B Country Dummy Coefficients (reference = Italy)**

| Country | Estimate | z | p-value |
|---|---|---|---|
| Hungary (HU) | +2.535 | +22.38 | <0.001 |
| Cyprus (CY) | +2.327 | +14.36 | <0.001 |
| Greece (GR) | +1.713 | +19.79 | <0.001 |
| Slovakia (SK) | +1.498 | +14.71 | <0.001 |
| Israel (IL) | +1.376 | +10.63 | <0.001 |
| Estonia (EE) | +1.143 | +11.72 | <0.001 |
| Austria (AT) | +0.951 | +11.63 | <0.001 |
| Bulgaria (BG) | +0.803 | +9.53 | <0.001 |
| Finland (FI) | +0.680 | +7.71 | <0.001 |
| Poland (PL) | +0.659 | +6.94 | <0.001 |
| Lithuania (LT) | +0.549 | +5.69 | <0.001 |
| Latvia (LV) | +0.392 | +3.54 | <0.001 |
| Montenegro (ME) | +0.331 | +3.59 | <0.001 |
| Ukraine (UA) | +0.277 | +2.86 | 0.004 |
| Netherlands (NL) | +0.261 | +2.96 | 0.003 |
| Serbia (RS) | +0.192 | +1.92 | 0.055 |
| Portugal (PT) | +0.134 | +1.38 | 0.169 |
| Germany (DE) | +0.038 | +0.47 | 0.639 |
| Ireland (IE) | +0.017 | +0.19 | 0.846 |
| Croatia (HR) | −0.010 | −0.11 | 0.909 |
| Slovenia (SI) | −0.020 | −0.20 | 0.840 |
| Belgium (BE) | −0.179 | −1.97 | 0.048 |
| Switzerland (CH) | −0.181 | −1.85 | 0.064 |
| France (FR) | −0.309 | −3.39 | <0.001 |
| Great Britain (GB) | −0.364 | −3.73 | <0.001 |
| Iceland (IS) | −0.369 | −3.04 | 0.002 |
| Spain (ES) | −0.393 | −4.39 | <0.001 |
| Norway (NO) | −1.003 | −8.98 | <0.001 |
| Sweden (SE) | −1.142 | −9.70 | <0.001 |

These coefficients represent the expected difference in log-odds of restrictionism between each country and Italy, **after controlling for all individual-level predictors**. Hungary's coefficient of +2.535 is enormous: an identical individual — same age, education, political values, income — is predicted to have dramatically higher log-odds of being restrictionist simply by being in Hungary rather than Italy. Conversely, a Swedish respondent with identical individual characteristics is 1.14 log-odds less likely to be restrictionist than their Italian counterpart. This is the strongest evidence for the claim that country is not just correlated with restrictionism, but independently associated with it beyond individual attributes.

Several country differences are not statistically significant from Italy: Germany, Ireland, Croatia, Slovenia, Portugal, and Serbia are all statistically indistinguishable from the Italian baseline at conventional thresholds.

---

### 3.3 Model 2: Linear Discriminant Analysis (LDA)

LDA assumes that the class-conditional distributions of predictors are multivariate normal with equal covariance matrices across classes — assumptions that are almost certainly violated here, given the mix of ordinal survey scales, binary dummies, and a 30-level categorical country variable. Despite this, LDA achieves AUC = **0.784**, essentially matching logistic regression (difference: +0.0003).

This near-tie is worth explaining. When decision boundaries are genuinely close to linear — which they tend to be in large social surveys with continuous and ordinal predictors — both methods perform similarly. The logistic regression is more general (it does not assume normality), but LDA leverages the pooled covariance structure efficiently when its assumptions approximately hold. The practical conclusion is that the linear decision surface is a reasonable approximation of the true boundary in this dataset.

---

### 3.4 Model 3: Random Forest

The Random Forest was trained with 500 trees and the default `mtry = floor(sqrt(p))` = 4 variables tried at each split. The out-of-bag (OOB) error rate is 27.63%, and the test set AUC is **0.801** — a meaningful improvement over both logistic regression and LDA.

Variable importance is measured by Mean Decrease in Accuracy (MDA): how much the model's accuracy drops when a given variable's values are randomly permuted in the OOB samples. A large drop indicates that the variable carries real information the model relies on.

![Figure 6 — Variable Importance: Random Forest (Mean Decrease Accuracy)](Plots/supervised_p6_varImportance_rf.png)
*Figure 6. Random Forest variable importance measured by Mean Decrease in Accuracy. Each point shows how much model accuracy drops when that variable is permuted out-of-bag. ESS Round 11 training set, N = 29,856.*

`cntry` has an MDA of 168.8 — more than twice the importance of the next variable (`euftf` at 88.0, `lrscale` at 71.3). The dominance of the country variable confirms the logistic regression result through a completely different, non-parametric methodology: **country is not just statistically associated with restrictionism — it is the most informative predictor by a wide margin.** Beyond country, education (`eisced`, 46.6), political trust (`trstplt`, 44.8), and age (`agea`, 43.9) follow, with a relatively flat importance distribution beyond the top five.

The Random Forest OOB confusion matrix shows that class errors are reasonably symmetric: 29.1% for the permissive class and 26.0% for the restrictionist class, suggesting the model does not sacrifice one class for the other.

---

### 3.5 Model 4: Gradient Boosting Machine (GBM)

The GBM was trained with a Bernoulli distribution (binary outcome), using 1,000 trees, interaction depth of 4, a learning rate of 0.05, and 5-fold internal cross-validation to select the optimal number of trees. CV selected **978 trees** as optimal. The test set AUC is **0.805**, the best of the four models.

![Figure 7 — Variable Importance: GBM (Relative Influence)](Plots/supervised_p7_varImportance_gbm.png)
*Figure 7. GBM variable importance measured by relative influence (%), computed across all 978 optimal boosting iterations. ESS Round 11 training set, N = 29,856.*

The GBM importance plot reinforces the Random Forest findings with striking consistency. `cntry` accounts for **54.5%** of total relative influence — more than half of all predictive information comes from knowing which country the respondent lives in. The second predictor, `euftf`, contributes 11.3%, and `lrscale` contributes 7.6%. Age (`agea`, 4.9%) and education (`eisced`, 4.4%) follow. All remaining variables contribute less than 3% individually.

The redundancy across methods is analytically useful: three very different algorithms — a parametric linear model, a non-parametric ensemble averaging model, and a sequential boosting algorithm — all agree on the ranking of the most important predictors. This convergence makes the findings robust to any particular modelling assumption.

#### Full Model Comparison

| Model | AUC |
|---|---|
| Logistic A — no country | 0.730 |
| Logistic B — with country | 0.784 |
| LDA | 0.784 |
| Random Forest | 0.802 |
| **GBM (best)** | **0.805** |

The ensemble methods (Random Forest, GBM) outperform the linear classifiers by roughly 2 AUC points. This reflects their ability to capture interaction effects and non-linear relationships — for example, the way education and political position might jointly amplify restrictionism in some contexts but not others. That said, the logistic coefficients remain the most interpretable output, and they tell a consistent story.

---

### 3.6 Robustness Check: Alternative Target Definition

The primary target was built from three items measuring **preferred immigration levels** ("how many should be allowed"). An alternative battery — `imbgeco`, `imueclt`, `imwbcnt` — measures the perceived **impact** of immigration on the economy, culture, and quality of life (scale 0–10, higher = more positive). These tap a related but conceptually distinct dimension: not what immigration policy should be, but what immigration does.

The GBM was refit on an alternative binary target derived from this impact battery (below-median impact score = hostile). The result:

| Target | AUC |
|---|---|
| Primary (restriction preferences) | 0.805 |
| Alternative (impact perceptions) | 0.823 |
| Difference | +0.018 |

The similarity in AUC confirms that the predictive structure is consistent across both dimensions of immigration attitudes. The alternative target is slightly more predictable (AUC = 0.823), possibly because the 0–10 impact items provide finer-grained discrimination and are less affected by the ceiling/floor effects present in the 1–4 restriction scale. Either way, the same variables — led by country, EU attachment, and left-right position — structure both constructs.

---

### 3.7 Cross-Validation

Ten-fold cross-validation was applied to the GBM with the hyperparameters fixed at the values identified in Step 8 (978 trees, depth = 4, shrinkage = 0.05), so this CV estimates **predictive performance**, not hyperparameters.

| Metric | Value |
|---|---|
| Mean AUC (10-fold CV) | 0.802 |
| SD across folds | 0.011 |
| 95% CI | [0.781, 0.823] |

The CV mean (0.802) is within 0.003 of the test-set AUC (0.805), and the narrow standard deviation (0.011) confirms that performance is stable across folds. The model is not overfitting to a particular train/test partition.

---

## 4. Theoretical Background

The empirical findings connect to two overlapping bodies of theory in political sociology and social psychology.

### Institutional Trust and Governance Quality

The country-level effects documented in Section 3.2 — and the prominent role of country in the variable importance plots — align with theories linking governance quality and institutional trust to outgroup attitudes. Countries with higher institutional trust (the Nordic countries, Switzerland, Germany) are also the most permissive. Where trust in government, parliament, and politicians is low, citizens may look for alternative explanations for perceived social problems, and immigration often becomes a salient target. The individual-level trust variables (`trstplt`, `trstprl`, `ppltrst`, `pplfair`) all show significant negative associations with restrictionism in logistic regression, consistent with this account — though the effects are modest in size compared to EU attachment and left-right position.

This does not establish causality. Low trust and restrictive attitudes may both reflect underlying economic dissatisfaction or cultural anxiety rather than one causing the other. The data cannot distinguish between these mechanisms.

### Economic Threat and Social Identity Theories

Two theories dominate the academic debate on immigration attitudes:

1. **Economic threat theory** holds that native workers, particularly those in lower-skilled occupations, perceive immigrants as labour market competition, driving restrictive attitudes among the less educated and economically precarious. The education gradient (Figure 2) and the income feeling coefficient in logistic regression are consistent with this account.

2. **Social identity and cultural threat theory** holds that immigration attitudes are primarily driven by perceived threats to national identity and cultural homogeneity rather than material self-interest. The dominant role of left-right position and EU attachment — both of which are more about values than economics — provides stronger support for this view in the present data. The fact that the unemployed (`uempla`) are not significantly more restrictionist also weakens the pure economic threat narrative.

The data suggest both mechanisms are present, but the value-based predictors — political position, EU attachment — outperform the economic ones in terms of effect size and statistical precision. This is consistent with the finding that cultural threat concerns are the primary driver of immigration restrictionism in contemporary European surveys.

### The Country Effect as Cultural Context

The most theoretically striking result is the size and persistence of country effects after individual controls. This cannot be fully explained by any single theory — it reflects the cumulative effect of national political cultures, media environments, historical experiences with migration, and the strength of nativist political parties. Hungary's coefficient of +2.535 (relative to Italy) implies that even an affluent, highly educated, politically centrist Hungarian respondent is far more likely to hold restrictive views than a comparable Italian. This suggests that immigration attitudes are partly socialised at a national level in ways that individual attributes cannot fully capture.

---

## 5. Conclusions

This analysis applied four supervised classification methods to predict immigration restrictionism among 37,318 European respondents from ESS Round 11. The five key findings from Section 2 are confirmed and can now be stated with supporting evidence:

**Finding 1 — Country is the dominant predictor.** Adding country fixed effects to logistic regression raises AUC by 0.054 (from 0.730 to 0.784). In Random Forest, `cntry` achieves an MDA of 168.8 — more than twice the next predictor. In GBM, it accounts for 54.5% of all relative influence. Across three independent methods, country is not just the most important predictor: it is uniquely important.

**Finding 2 — The Europe-wide restrictionism gap is enormous.** Sweden (14.6%) and Hungary (89.6%) sit at opposite ends of a six-fold range. Even after individual controls, the country dummy coefficients span from −1.14 (Sweden) to +2.54 (Hungary) in log-odds. Italy sits at 47.3%, roughly mid-table and not statistically distinguishable from Germany, Ireland, Croatia, or Slovenia in the full model.

**Finding 3 — EU attachment and political position are the strongest individual-level predictors.** `euftf` (−0.151 per unit) and `lrscale` (+0.158 per unit) are the two highest-z individual-level coefficients, and they rank second and third in both the RF and GBM importance plots. Euroscepticism and right-wing political identity are the clearest attitudinal fingerprints of the restrictionist respondent.

**Finding 4 — Education has a consistent, monotonic negative relationship with restrictionism.** The gradient from the below-lower-secondary to postgraduate level spans roughly 30 percentage points in raw rates (Figure 2) and yields a coefficient of −0.114 per education level in logistic regression. The relationship is not driven by country composition: it holds within the model controlling for all 29 country dummies.

**Finding 5 — The GBM achieves AUC = 0.805, and the result is robust.** The alternative impact-battery target yields AUC = 0.823 under the same model specification. Ten-fold cross-validation produces a mean AUC of 0.802 (95% CI: [0.781, 0.823]), confirming that the predictive structure is stable and does not depend on the train/test partition or the precise operationalisation of the outcome.

Taken together, the analysis demonstrates that immigration restrictionism in Europe is a dual phenomenon: shaped by powerful cross-national structural forces that individual predictors cannot displace, and meaningfully predicted — even within countries — by a respondent's political values, education, and EU attachment. The model that best discriminates restrictionists from permissive respondents is one that knows both who the respondent is and where they live.

---

## Appendix — R Code

The following code is fully reproducible. Setting the working directory to the project root and sourcing the script will regenerate all results and figures reported in this paper.

```r
# =============================================================================
# REPORT 1 - SUPERVISED LEARNING
# Predicting Immigration Restrictionism in Europe
# ESS Round 11 (ESS11e04_1.csv)
# Statistical Learning | Prof. Silvia Salini | University of Milan
# =============================================================================

# ── STEP 1: Environment Setup ─────────────────────────────────────────────────

# Install required packages (run once for reproducibility, then comment out)
# install.packages(c("tidyverse", "caret", "randomForest", "gbm", "MASS", "pROC"))

library(tidyverse)     # data wrangling (also loads ggplot2)
library(caret)         # train/test split, cross-validation
library(randomForest)  # Model 3: Random Forest
library(gbm)           # Model 4: Gradient Boosting
library(MASS)          # Model 2: LDA
library(pROC)          # ROC curves and AUC

# Resolve conflict: randomForest overrides ggplot2's margin
margin <- ggplot2::margin
# Set working directory to project root (adjust path if needed, or open via .Rproj)
setwd("d:/University/Master's Degree/University of Milan/1st Year/Machine Learning & Statistical Learning/Statistical Learning Module/Project")

# Prevent Rplots.pdf creation in non-interactive sessions
pdf(NULL)

# Load the dataset
ess_raw_50k <- read.csv("Dataset/ESS11e04_1.csv")

# Confirm load
cat("Raw Dimensions:", dim(ess_raw_50k), "\n")          # Expect 50116 rows × 691 columns
cat("Number of Countries:", length(unique(ess_raw_50k$cntry)), "\n")   # Expect 30


# ── STEP 2: Variable Selection ────────────────────────────────────────────────

# Variable group
target_vars     <- c("imsmetn", "imdfetn", "impcntr")
robustness_vars <- c("imbgeco", "imueclt", "imwbcnt")
predictor_vars  <- c(
  "cntry",                              # Country (key structural predictor - 30 levels)
  "gndr", "agea", "eisced", "domicil",  # Demographics
  "hincfel", "pdwrk", "uempla",         # Economic position
  "lrscale", "polintr", "gincdif",      # Political values
  "trstplt", "trstprl", "stfgov",       # Institutional trust
  "euftf",                              # EU attachment
  "ppltrst", "pplfair",                 # Social trust
  "rlgblg", "rlgatnd",                  # Religion
  "brncntr",                            # Migration background (born in country)
  "netusoft"                            # Internet use frequency
)

# Subset to needed columns only
df <- ess_raw_50k[, c(predictor_vars, target_vars, robustness_vars)]
cat("\nSubset dimensions:", dim(df), "\n")


# ── STEP 2 (cont.): Per-Variable NA Replacement ───────────────────────────────
#
# ESS uses different missing codes depending on the variable's scale.
# We NEVER apply a generic recode - we go variable by variable.
#
# Classes of special codes in ESS R11:
#   Scale 0–10  → Refusal=77, Don't know=88, No answer=99
#   Scale 1–4/5/7 → Refusal=7, Don't know=8, No answer=9
#   agea        → Not available=999 (no refusal/don't know)
#   gndr        → No answer=9 (no refusal/don't know)
#   eisced      → Refusal=77, Don't know=88, No answer=99  (55=Other → treat as NA)
#   pdwrk/uempla → binary 0/1 - no special codes apply

# Group 1 - special codes are 77, 88, 99 → replace with NA
# Includes all 0–10 scale variables
codes_77_88_99 <- c("lrscale", "trstplt", "trstprl", "stfgov", "euftf",
                    "ppltrst", "pplfair",
                    "imbgeco", "imueclt", "imwbcnt",  # robustness items, also 0-10
                    "rlgatnd")                         # 1-7 scale, same special codes

df[codes_77_88_99] <- lapply(df[codes_77_88_99], function(x) {
  x[x %in% c(77, 88, 99)] <- NA
  x
})

# Group 2 - special codes are 7, 8, 9 → replace with NA
# All short-scale (1–4 or 1–5) ordinal and binary variables
codes_7_8_9 <- c("imsmetn", "imdfetn", "impcntr",  # 1–4: target items
                 "hincfel",                          # 1–4: income feeling
                 "domicil",                          # 1–5: urban/rural
                 "polintr",                          # 1–4: political interest
                 "gincdif",                          # 1–5: govt reduce inequality
                 "rlgblg",                           # 1–2: belongs to religion
                 "netusoft",                         # 1–5: internet use
                 "brncntr")                          # 1–2: born in country

df[codes_7_8_9] <- lapply(df[codes_7_8_9], function(x) {
  x[x %in% c(7, 8, 9)] <- NA
  x
})

# Group 3 - Standalone variables with their own code structures
df$agea[df$agea == 999]                      <- NA  # calculated var; 999 = not available
df$gndr[df$gndr == 9]                        <- NA  # 9 = no answer (no refusal code)
df$eisced[df$eisced %in% c(0, 55, 77, 88, 99)] <- NA  # 0=unclassifiable, 55=other, 77/88/99 standard

# pdwrk, uempla: binary 0/1 - no special codes to remove


# ── STEP 2 (cont.): Valid Range Enforcement ──────────────────────────────────
#
# Belt-and-suspenders check: zero out anything still outside the documented valid range.
# This catches any edge cases not handled by the code removal above.

valid_ranges <- list(
  imsmetn  = c(1, 4),
  imdfetn  = c(1, 4),
  impcntr  = c(1, 4),
  imbgeco  = c(0, 10),
  imueclt  = c(0, 10),
  imwbcnt  = c(0, 10),
  gndr     = c(1, 2),
  agea     = c(15, 110),
  eisced   = c(1, 7),   # 1–7 = education levels; 0 already set to NA above
  domicil  = c(1, 5),
  hincfel  = c(1, 4),
  pdwrk    = c(0, 1),
  uempla   = c(0, 1),
  lrscale  = c(0, 10),
  polintr  = c(1, 4),
  gincdif  = c(1, 5),
  trstplt  = c(0, 10),
  trstprl  = c(0, 10),
  stfgov   = c(0, 10),
  euftf    = c(0, 10),
  ppltrst  = c(0, 10),
  pplfair  = c(0, 10),
  rlgblg   = c(1, 2),
  rlgatnd  = c(1, 7),
  brncntr  = c(1, 2),
  netusoft = c(1, 5)
)

for (var in names(valid_ranges)) {
  if (var %in% names(df)) {
    lo <- valid_ranges[[var]][1]
    hi <- valid_ranges[[var]][2]
    df[[var]][df[[var]] < lo | df[[var]] > hi] <- NA
  }
}


# ── STEP 2 (cont.): Build the Target Variable ────────────────────────────────

# Average the three primary restrictionism items (1=many allowed, 4=none allowed)
# Higher score = more restrictive/hostile
df$restrictionism_composite_score <- rowMeans(df[, target_vars], na.rm = FALSE)

# Binary target: above median = restrictionist (1), at/below = permissive (0)
median_restrictionism_cutoff <- median(df$restrictionism_composite_score, na.rm = TRUE)
df$restrictionist <- ifelse(df$restrictionism_composite_score > median_restrictionism_cutoff, 1, 0)
df$restrictionist <- as.factor(df$restrictionist)

cat("\n── Target variable ──\n")
cat("Median threshold:", median_restrictionism_cutoff, "\n")
print(table(df$restrictionist, useNA = "always"))
cat("Class proportions (%):", round(prop.table(table(df$restrictionist)) * 100, 1), "\n")


# ── STEP 2 (cont.): Drop NAs and Finalise Modelling Dataset ──────────────────

# Build modelling dataframe: predictors + binary target (robustness items kept separate)
model_vars <- c(predictor_vars, "restrictionist")
df_model   <- df[, model_vars]
df_model   <- na.omit(df_model)

cat("\n── After dropping NAs ──\n")
cat("Rows remaining:", nrow(df_model), "\n")
cat("Class split:\n")
print(table(df_model$restrictionist))
cat("Class proportions (%):", round(prop.table(table(df_model$restrictionist)) * 100, 1), "\n")

cat("\n── Missingness by variable (before NA drop) ──\n")
missingness <- sort(colSums(is.na(df[, model_vars])), decreasing = TRUE)
print(missingness[missingness > 0])


# ── STEP 3: Exploratory Data Analysis (EDA) ──────────────────────────────────
#
# Goal: Plots that tell the story before modelling.
# All plots saved to a /Plots folder in the project root.

dir.create("Plots", showWarnings = FALSE)

# Work from df_model (complete cases only)
# Temporary numeric helper for computing group means
df_model$restrictionist_numeric <- as.numeric(as.character(df_model$restrictionist))


# ── Shared palette & theme (define ONCE here, used by all plots) ──────────────
CLR_LO <- "#74add1"   # muted blue  (low importance)
CLR_HI <- "#d73027"   # red-orange  (high importance)

theme_report <- function(base_size = 12) {
  theme_minimal(base_size = base_size) +
    theme(
      plot.title       = element_text(face = "bold", size = base_size + 2, hjust = 0),
      plot.subtitle    = element_text(color = "grey45", size = base_size - 2,
                                      hjust = 0, margin = margin(b = 12)),
      plot.caption     = element_text(color = "grey55", size = base_size - 3,
                                      hjust = 0, margin = margin(t = 8)),
      plot.margin      = margin(20, 25, 15, 20),
      panel.grid.minor = element_blank(),
      panel.grid.major = element_line(color = "grey92", linewidth = 0.4),
      axis.text        = element_text(size = base_size - 1, color = "grey40"),
      axis.title       = element_text(size = base_size - 1),
      axis.title.x     = element_text(margin = margin(t = 8)),
      axis.title.y     = element_text(margin = margin(r = 8))
    )
}


# ── PLOT 1: Restrictionism rate by country ────────────────────────────────────
country_restrictionism_rates <- df_model %>%
  group_by(cntry) %>%
  summarise(rate = mean(restrictionist_numeric), n = n(), .groups = "drop") %>%
  arrange(rate) %>%
  mutate(cntry = factor(cntry, levels = cntry))

p1 <- ggplot(country_restrictionism_rates, aes(x = cntry, y = rate, fill = rate)) +
  geom_col(width = 0.72) +
  geom_hline(yintercept = 0.5, linetype = "dashed", colour = "grey45", linewidth = 0.45) +
  scale_fill_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_y_continuous(
    labels = scales::percent_format(accuracy = 1),
    limits = c(0, 1),
    expand = expansion(mult = c(0, 0.04))
  ) +
  labs(
    title    = "Immigration Restrictionism Rate by Country",
    subtitle = "Share of respondents classified as restrictionist (above-median composite score)",
    x = NULL, y = "Restrictionist rate",
    caption  = "ESS Round 11 | N = 37,318 complete cases"
  ) +
  theme_report() +
  theme(
    axis.text.x        = element_text(angle = 45, hjust = 1),
    panel.grid.major.x = element_blank()
  )

ggsave("Plots/supervised_p1_country_rates.png", p1, width = 10, height = 5.5, dpi = 200, bg = "white")
print(p1)

cat("\n── Restrictionism rate by country (low to high) ──\n")
print(as.data.frame(country_restrictionism_rates[, c("cntry", "rate", "n")]), digits = 3)


# ── PLOT 2: Restrictionism rate by education level ────────────────────────────
education_restrictionism_rates <- df_model %>%
  group_by(eisced) %>%
  summarise(rate = mean(restrictionist_numeric), n = n(), .groups = "drop") %>%
  filter(!is.na(eisced))

educ_labels <- c("1" = "< Lower\nsecondary",
                 "2" = "Lower\nsecondary",
                 "3" = "Lower upper\nsecondary",
                 "4" = "Upper\nsecondary",
                 "5" = "Sub-degree\nvocational",
                 "6" = "BA level",
                 "7" = ">= MA level")

p2 <- ggplot(education_restrictionism_rates, aes(x = factor(eisced), y = rate, fill = rate)) +
  geom_col(width = 0.65) +
  geom_text(aes(label = paste0("n=", scales::comma(n))),
            vjust = -0.4, size = 3, colour = "grey45") +
  scale_fill_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_x_discrete(labels = educ_labels) +
  scale_y_continuous(
    labels = scales::percent_format(accuracy = 1),
    limits = c(0, 0.75),
    expand = expansion(mult = c(0, 0.1))
  ) +
  labs(
    title    = "Restrictionism Rate by Education Level",
    subtitle = "ES-ISCED harmonised scale - higher education consistently predicts lower restrictionism",
    x = "Education level (ES-ISCED)", y = "Restrictionist rate",
    caption  = "ESS Round 11 | N = 37,318 complete cases"
  ) +
  theme_report() +
  theme(panel.grid.major.x = element_blank())

ggsave("Plots/supervised_p2_education_rates.png", p2, width = 8, height = 5.5, dpi = 200, bg = "white")
print(p2)


# ── PLOT 3: Restrictionism rate by left-right self-placement ──────────────────
leftright_restrictionism_rates <- df_model %>%
  group_by(lrscale) %>%
  summarise(rate = mean(restrictionist_numeric), n = n(), .groups = "drop") %>%
  filter(!is.na(lrscale))

p3 <- ggplot(leftright_restrictionism_rates, aes(x = lrscale, y = rate)) +
  geom_smooth(method = "loess", se = TRUE, colour = "grey55",
              fill = "grey88", linewidth = 0.7, span = 0.75) +
  geom_point(aes(size = n, colour = rate), alpha = 0.9) +
  scale_colour_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_x_continuous(breaks = 0:10,
                     labels = c("0\n(Left)", as.character(1:9), "10\n(Right)")) +
  scale_y_continuous(labels = scales::percent_format(accuracy = 1)) +
  scale_size_continuous(name = "N respondents", range = c(2, 9),
                        labels = scales::comma) +
  labs(
    title    = "Restrictionism Rate by Left–Right Political Self-Placement",
    subtitle = "Point size = N respondents; band = 95% CI from LOESS smooth",
    x = "Left–right scale", y = "Restrictionist rate",
    caption  = "ESS Round 11 | lrscale NA excluded (14.9% of respondents)"
  ) +
  theme_report() +
  theme(legend.position = "right")

ggsave("Plots/supervised_p3_leftright_rates.png", p3, width = 8, height = 5, dpi = 200, bg = "white")
print(p3)


# ── PLOT 4: Missingness by predictor ─────────────────────────────────────────
missingness_df <- data.frame(
  variable  = names(missingness[missingness > 0]),
  n_missing = as.integer(missingness[missingness > 0]),
  pct       = as.numeric(missingness[missingness > 0]) / nrow(df) * 100
) %>%
  filter(variable != "restrictionist") %>%
  arrange(desc(n_missing)) %>%
  mutate(variable = factor(variable, levels = rev(variable)))

p4 <- ggplot(missingness_df, aes(x = pct, y = variable, fill = pct)) +
  geom_col(width = 0.65) +
  geom_text(aes(label = paste0(round(pct, 1), "%")),
            hjust = -0.15, size = 3.2, colour = "grey35") +
  scale_fill_gradient(low = "grey75", high = "#fc8d59", guide = "none") +
  scale_x_continuous(
    expand = expansion(mult = c(0, 0.18)),
    labels = function(x) paste0(x, "%")
  ) +
  labs(
    title    = "Missing Data by Predictor Variable",
    subtitle = "% of all 50,116 respondents | listwise deletion applied to model dataset",
    x = "% missing", y = NULL,
    caption  = "ESS Round 11"
  ) +
  theme_report() +
  theme(panel.grid.major.y = element_blank())

ggsave("Plots/supervised_p4_missingness.png", p4, width = 7, height = 5, dpi = 200, bg = "white")
print(p4)

cat("\nEDA complete - 4 plots saved to /Plots\n")


# ── STEP 4: Encoding and Final Dataset Preparation ────────────────────────────

# Country: set Italy (IT) as reference level
df_model$cntry <- relevel(factor(df_model$cntry), ref = "IT")

# Binary variables → factor
df_model$gndr    <- factor(df_model$gndr)    # 1=Male, 2=Female
df_model$rlgblg  <- factor(df_model$rlgblg)  # 1=Yes, 2=No
df_model$brncntr <- factor(df_model$brncntr) # 1=Born in country, 2=No
df_model$pdwrk   <- factor(df_model$pdwrk)   # 0=Not in paid work, 1=Yes
df_model$uempla  <- factor(df_model$uempla)  # 0=Not unemployed, 1=Yes

# Ordinal variables (eisced, domicil, hincfel, polintr, gincdif, rlgatnd, netusoft):
# kept as numeric - tree models handle them naturally; logistic treats as continuous
# (standard and defensible for ordered survey scales)

# Remove temporary helper column
df_model$restrictionist_numeric <- NULL

cat("\n── Encoding check ──\n")
cat("cntry reference level:", levels(df_model$cntry)[1], "\n")
cat("gndr levels:", levels(df_model$gndr), "\n")
cat("restrictionist levels:", levels(df_model$restrictionist), "\n")


# ── Train / Test Split: 80% train, 20% test ───────────────────────────────────

set.seed(77)
train_idx  <- createDataPartition(df_model$restrictionist, p = 0.80, list = FALSE)
train_data <- df_model[ train_idx, ]
test_data  <- df_model[-train_idx, ]

cat("\n── Train / Test split ──\n")
cat("Train rows:", nrow(train_data), "\n")
cat("Test rows: ", nrow(test_data),  "\n")
cat("Train class split (%):",
    round(prop.table(table(train_data$restrictionist)) * 100, 1), "\n")
cat("Test class split (%):",
    round(prop.table(table(test_data$restrictionist)) * 100, 1), "\n")


# ── STEP 5: Model 1 - Logistic Regression ────────────────────────────────────
#
# Two models: A (without country) and B (with country).
# The AUC gap between them is the central finding of Report 1.

# ── Model A: Without country ──────────────────────────────────────────────────

glm_without_country <- glm(
  restrictionist ~ gndr + agea + eisced + domicil +
    hincfel + pdwrk + uempla +
    lrscale + polintr + gincdif +
    trstplt + trstprl + stfgov +
    euftf +
    ppltrst + pplfair +
    rlgblg + rlgatnd +
    brncntr + netusoft,
  data   = train_data,
  family = binomial
)

pred_prob_without_country <- predict(glm_without_country, newdata = test_data, type = "response")
roc_logistic_without_country  <- roc(test_data$restrictionist, pred_prob_without_country, quiet = TRUE)
auc_logistic_without_country  <- as.numeric(auc(roc_logistic_without_country))

cat("\n── Model A (Logistic, no country) ──\n")
cat("AUC:", round(auc_logistic_without_country, 4), "\n")


# ── Model B: With country ─────────────────────────────────────────────────────

glm_with_country <- glm(
  restrictionist ~ .,
  data   = train_data,
  family = binomial
)

pred_prob_with_country <- predict(glm_with_country, newdata = test_data, type = "response")
roc_logistic_with_country  <- roc(test_data$restrictionist, pred_prob_with_country, quiet = TRUE)
auc_logistic_with_country  <- as.numeric(auc(roc_logistic_with_country))

cat("\n── Model B (Logistic, with country) ──\n")
cat("AUC:", round(auc_logistic_with_country, 4), "\n")
cat("AUC gain from adding country:", round(auc_logistic_with_country - auc_logistic_without_country, 4), "\n")


# ── ROC comparison plot ───────────────────────────────────────────────────────
roc_df <- bind_rows(
  tibble(
    fpr   = 1 - roc_logistic_without_country$specificities,
    tpr   = roc_logistic_without_country$sensitivities,
    model = paste0("Without country  (AUC = ", round(auc_logistic_without_country, 3), ")")
  ),
  tibble(
    fpr   = 1 - roc_logistic_with_country$specificities,
    tpr   = roc_logistic_with_country$sensitivities,
    model = paste0("With country  (AUC = ", round(auc_logistic_with_country, 3), ")")
  )
) %>%
  mutate(model = factor(model, levels = unique(model)))

p5 <- ggplot(roc_df, aes(x = fpr, y = tpr, colour = model)) +
  geom_abline(intercept = 0, slope = 1, linetype = "dashed",
              colour = "grey65", linewidth = 0.5) +
  geom_line(linewidth = 1.1) +
  scale_colour_manual(values = c("#4575b4", "#d73027"), name = NULL) +
  scale_x_continuous(
    labels = scales::percent_format(accuracy = 1),
    limits = c(0, 1), expand = expansion(add = c(0.005, 0.005))
  ) +
  scale_y_continuous(
    labels = scales::percent_format(accuracy = 1),
    limits = c(0, 1), expand = expansion(add = c(0.005, 0.005))
  ) +
  labs(
    title    = "ROC Curves - Logistic Regression",
    subtitle = "Classifier comparison with and without country fixed effects",
    x        = "False Positive Rate (1 − Specificity)",
    y        = "True Positive Rate (Sensitivity)"
  ) +
  theme_report() +
  theme(
    legend.position   = c(0.72, 0.13),
    legend.background = element_rect(fill = "white", colour = "grey88", linewidth = 0.3),
    legend.margin     = margin(5, 10, 5, 10),
    legend.key.width  = unit(1.5, "cm")
  )

ggsave("Plots/supervised_p5_roc_logistic_comparison.png", p5,
       width = 7, height = 7, dpi = 200, bg = "white")
print(p5)


# ── Coefficient inspection for Model B ───────────────────────────────────────

coefs_logistic_with_country <- as.data.frame(summary(glm_with_country)$coefficients)
coefs_logistic_with_country$variable <- rownames(coefs_logistic_with_country)
rownames(coefs_logistic_with_country) <- NULL
coefs_logistic_with_country <- coefs_logistic_with_country[, c("variable", "Estimate", "Std. Error", "z value", "Pr(>|z|)")]

# Individual-level predictors - sorted by absolute estimate (effect size)
cat("\n── Model B: Individual-level coefficients (non-country) ──\n")
indiv_coefs_logistic_with_country <- coefs_logistic_with_country[!grepl("^cntry", coefs_logistic_with_country$variable), ]
print(indiv_coefs_logistic_with_country[order(abs(indiv_coefs_logistic_with_country$Estimate), decreasing = TRUE), ], digits = 3, row.names = FALSE)

# Country dummies - sorted high to low (most restrictive vs. Italy at top)
cat("\n── Model B: Country coefficients (reference = Italy) ──\n")
country_dummy_coefs <- coefs_logistic_with_country[grepl("^cntry", coefs_logistic_with_country$variable), ]
print(country_dummy_coefs[order(country_dummy_coefs$Estimate, decreasing = TRUE), ], digits = 3, row.names = FALSE)


# ── STEP 6: Model 2 - LDA ────────────────────────────────────────────────────
#
# Linear Discriminant Analysis assumes multivariate normality and equal covariance
# matrices across classes. Expected to underperform logistic on ordinal survey data.
# The comparison is the analytical point - not the performance itself.
#
# Note: MASS::lda() and dplyr::select() conflict - using :: notation to be explicit.

lda_model <- MASS::lda(restrictionist ~ ., data = train_data)

lda_pred  <- predict(lda_model, newdata = test_data)
prob_lda  <- lda_pred$posterior[, "1"]  # P(restrictionist = 1)
roc_lda   <- roc(test_data$restrictionist, prob_lda, quiet = TRUE)
auc_lda   <- as.numeric(auc(roc_lda))

cat("\n── Model 2 (LDA) ──\n")
cat("AUC:", round(auc_lda, 4), "\n")
cat("vs. Logistic B:", round(auc_logistic_with_country, 4),
    " | difference:", round(auc_lda - auc_logistic_with_country, 4), "\n")


# ── Running model comparison table ───────────────────────────────────────────

running_model_comparison <- data.frame(
  Model = c("Logistic (no country)", "Logistic (with country)", "LDA"),
  AUC   = round(c(auc_logistic_without_country, auc_logistic_with_country, auc_lda), 4)
)
cat("\n── Model comparison so far ──\n")
print(running_model_comparison, row.names = FALSE)


# ── STEP 7: Model 3 - Random Forest ──────────────────────────────────────────
#
# Key contribution: variable importance tells us which predictors actually matter.
# Expected: cntry will dominate, followed by lrscale and eisced.
# This is the centrepiece visualization of Report 1.

set.seed(77)
rf_model <- randomForest(
  restrictionist ~ .,
  data       = train_data,
  ntree      = 500,
  importance = TRUE
)

# AUC on test set
prob_rf  <- predict(rf_model, newdata = test_data, type = "prob")[, "1"]
roc_rf   <- roc(test_data$restrictionist, prob_rf, quiet = TRUE)
auc_rf   <- as.numeric(auc(roc_rf))

cat("\n── Model 3 (Random Forest) ──\n")
cat("AUC:", round(auc_rf, 4), "\n")
print(rf_model)


# ── Variable importance plot ──────────────────────────────────────────────────
# Mean Decrease in Accuracy (MDA): how much AUC drops when a variable is permuted
# Mean Decrease in Gini (MDG): total decrease in node impurity from splits on that variable

rf_variable_importance_df <- as.data.frame(importance(rf_model))
rf_variable_importance_df$variable <- rownames(rf_variable_importance_df)
rf_variable_importance_df <- rf_variable_importance_df[order(rf_variable_importance_df$MeanDecreaseAccuracy, decreasing = TRUE), ]

cat("\n── Variable importance (top 15 by Mean Decrease Accuracy) ──\n")
print(head(rf_variable_importance_df[, c("variable", "MeanDecreaseAccuracy", "MeanDecreaseGini")], 15),
      digits = 3, row.names = FALSE)


# ── p6: RF variable importance - lollipop ────────────────────────────────────
rf_plot_df <- rf_variable_importance_df %>%
  slice_head(n = 20) %>%
  mutate(variable = factor(variable, levels = rev(variable)))

p6 <- ggplot(rf_plot_df, aes(x = MeanDecreaseAccuracy, y = variable)) +
  geom_segment(aes(x = 0, xend = MeanDecreaseAccuracy, y = variable, yend = variable),
               color = "grey82", linewidth = 0.7) +
  geom_point(aes(color = MeanDecreaseAccuracy), size = 4) +
  scale_color_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_x_continuous(expand = expansion(mult = c(0, 0.08))) +
  labs(
    title    = "Variable Importance - Random Forest",
    subtitle = "Mean Decrease in Accuracy (permutation-based importance)",
    x        = "Mean Decrease Accuracy",
    y        = NULL
  ) +
  theme_report()

ggsave("Plots/supervised_p6_varImportance_rf.png", p6,
       width = 8, height = 6.5, dpi = 200, bg = "white")
print(p6)


# ── STEP 8: Model 4 - Gradient Boosting (GBM) ────────────────────────────────
#
# GBM sequentially builds weak learners, each correcting the previous one.
# cv.folds = 5 selects the optimal number of trees (n.trees) automatically.

set.seed(77)
gbm_model <- gbm(
  as.numeric(as.character(restrictionist)) ~ .,
  data             = train_data,
  distribution     = "bernoulli",
  n.trees          = 1000,
  interaction.depth = 4,
  shrinkage        = 0.05,
  n.minobsinnode   = 20,
  cv.folds         = 5,
  verbose          = FALSE
)

# Find optimal number of trees via CV
gbm_optimal_tree_count <- gbm.perf(gbm_model, method = "cv", plot.it = FALSE)
cat("\n── GBM optimal trees (CV):", gbm_optimal_tree_count, "──\n")

# AUC on test set using optimal trees
prob_gbm <- predict(gbm_model, newdata = test_data,
                    n.trees = gbm_optimal_tree_count, type = "response")
roc_gbm  <- roc(test_data$restrictionist, prob_gbm, quiet = TRUE)
auc_gbm  <- as.numeric(auc(roc_gbm))

cat("AUC:", round(auc_gbm, 4), "\n")


# ── GBM variable importance ───────────────────────────────────────────────────

gbm_variable_importance_df <- summary(gbm_model, n.trees = gbm_optimal_tree_count, plotit = FALSE)
cat("\n── GBM variable importance (top 15) ──\n")
print(head(gbm_variable_importance_df, 15), digits = 3, row.names = FALSE)

# ── p7: GBM variable importance - bar ────────────────────────────────────────
gbm_plot_df <- head(gbm_variable_importance_df, 15) %>%
  mutate(var = factor(var, levels = rev(var)))

p7 <- ggplot(gbm_plot_df, aes(x = rel.inf, y = var, fill = rel.inf)) +
  geom_col(width = 0.65) +
  geom_text(aes(label = sprintf("%.1f%%", rel.inf)),
            hjust = -0.15, size = 3.2, color = "grey35") +
  scale_fill_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_x_continuous(
    expand = expansion(mult = c(0, 0.18)),
    labels = function(x) paste0(x, "%")
  ) +
  labs(
    title    = "Variable Importance - GBM",
    subtitle = "Relative influence (%) across all boosting iterations",
    x        = "Relative Influence (%)",
    y        = NULL
  ) +
  theme_report()

ggsave("Plots/supervised_p7_varImportance_gbm.png", p7,
       width = 8, height = 6, dpi = 200, bg = "white")
print(p7)


# ── Final model comparison table ─────────────────────────────────────────────

final_four_model_comparison <- data.frame(
  Model = c("Logistic (no country)", "Logistic (with country)", "LDA",
            "Random Forest", "GBM"),
  AUC   = round(c(auc_logistic_without_country, auc_logistic_with_country, auc_lda,
                  auc_rf, auc_gbm), 4)
)
cat("\n── Final model comparison ──\n")
print(final_four_model_comparison, row.names = FALSE)
cat("\nBest model:", final_four_model_comparison$Model[which.max(final_four_model_comparison$AUC)], "\n")


# ── STEP 9: Robustness Check - Alternative target (0-10 impact battery) ───────
#
# Primary target used "how many should be allowed" (imsmetn, imdfetn, impcntr) - scale 1-4.
# Alternative target uses "impact assessment" (imbgeco, imueclt, imwbcnt) - scale 0-10.
# Higher score on impact items = MORE positive toward immigration (opposite direction).
# We flip: below median = hostile_impact (1), at/above median = tolerant (0).

robustness_predictor_vars   <- c(predictor_vars, robustness_vars)
df_rob     <- df[, c(robustness_predictor_vars)]
df_rob     <- na.omit(df_rob)

df_rob$composite_impact_score   <- rowMeans(df_rob[, robustness_vars], na.rm = FALSE)
impact_median_cutoff       <- median(df_rob$composite_impact_score, na.rm = TRUE)
df_rob$hostile_impact <- as.factor(ifelse(df_rob$composite_impact_score < impact_median_cutoff, 1, 0))

cat("\n── Robustness target ──\n")
cat("Median impact threshold:", impact_median_cutoff, "\n")
print(table(df_rob$hostile_impact))
cat("Class proportions (%):",
    round(prop.table(table(df_rob$hostile_impact)) * 100, 1), "\n")

df_rob$cntry   <- relevel(factor(df_rob$cntry),   ref = "IT")
df_rob$gndr    <- factor(df_rob$gndr)
df_rob$rlgblg  <- factor(df_rob$rlgblg)
df_rob$brncntr <- factor(df_rob$brncntr)
df_rob$pdwrk   <- factor(df_rob$pdwrk)
df_rob$uempla  <- factor(df_rob$uempla)

df_rob <- df_rob[, c(predictor_vars, "hostile_impact")]

set.seed(77)
rob_idx    <- createDataPartition(df_rob$hostile_impact, p = 0.80, list = FALSE)
rob_train  <- df_rob[ rob_idx, ]
rob_test   <- df_rob[-rob_idx, ]

cat("Robustness dataset rows - train:", nrow(rob_train), "| test:", nrow(rob_test), "\n")

set.seed(77)
gbm_robustness_model <- gbm(
  as.numeric(as.character(hostile_impact)) ~ .,
  data              = rob_train,
  distribution      = "bernoulli",
  n.trees           = 1000,
  interaction.depth = 4,
  shrinkage         = 0.05,
  n.minobsinnode    = 20,
  cv.folds          = 5,
  verbose           = FALSE
)

best_trees_rob <- gbm.perf(gbm_robustness_model, method = "cv", plot.it = FALSE)
prob_robustness       <- predict(gbm_robustness_model, newdata = rob_test,
                          n.trees = best_trees_rob, type = "response")
roc_robustness        <- roc(rob_test$hostile_impact, prob_robustness, quiet = TRUE)
auc_robustness        <- as.numeric(auc(roc_robustness))

cat("\n── Robustness check (GBM on impact battery) ──\n")
cat("AUC (primary target):    ", round(auc_gbm, 4), "\n")
cat("AUC (robustness target): ", round(auc_robustness,  4), "\n")
cat("Difference:              ", round(auc_robustness - auc_gbm, 4), "\n")


# ── STEP 10: Cross-Validation - 10-fold CV on best model (GBM) ───────────────
#
# Rigorous performance estimate using the full cleaned dataset (df_model).
# Hyperparameters fixed to optimal values from Step 8.

cat("\n── Step 10: 10-fold cross-validation (GBM) - this may take several minutes ──\n")

cv_control_10fold <- trainControl(
  method          = "cv",
  number          = 10,
  summaryFunction = twoClassSummary,
  classProbs      = TRUE,
  savePredictions = "final"
)

# caret needs factor levels that are valid R names
cv_model_data        <- df_model
levels(cv_model_data$restrictionist) <- c("perm", "rest")
cv_model_data$restrictionist <- relevel(cv_model_data$restrictionist, ref = "rest")

set.seed(77)
gbm_cv_results <- train(
  restrictionist ~ .,
  data      = cv_model_data,
  method    = "gbm",
  metric    = "ROC",
  trControl = cv_control_10fold,
  tuneGrid  = data.frame(
    n.trees           = gbm_optimal_tree_count,
    interaction.depth = 4,
    shrinkage         = 0.05,
    n.minobsinnode    = 20
  ),
  verbose   = FALSE
)

cv_auc    <- gbm_cv_results$results$ROC
cv_auc_sd <- gbm_cv_results$results$ROCSD

cat("\n── 10-fold CV results (GBM, fixed hyperparameters) ──\n")
cat("Mean AUC:", round(cv_auc, 4), "\n")
cat("SD AUC:  ", round(cv_auc_sd, 4), "\n")
cat("95% CI:  [",
    round(cv_auc - 1.96 * cv_auc_sd, 4), ",",
    round(cv_auc + 1.96 * cv_auc_sd, 4), "]\n")
```

---

*Data source: European Social Survey Round 11 (ESS11e04_1). Downloaded from [https://ess.sikt.no](https://ess.sikt.no). When citing: ESS ERIC (2024). ESS11 – integrated file, edition 4.1. Sikt – Norwegian Agency for Shared Services in Education and Research. https://doi.org/10.21338/ess11e04_1*
