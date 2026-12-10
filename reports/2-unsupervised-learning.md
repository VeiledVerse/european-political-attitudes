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
  - \usepackage{needspace}
---

\begin{center}
  {\LARGE \textbf{Report 2 — Unsupervised Learning}} \\[0.5em]
  {\large \textit{Mapping Europe's Political Soul}} \\[1.5em]
  {\large European Social Survey, Round 11 (2023/24) \\ Course: Statistical Learning (Prof. Silvia Salini) \\ University of Milan} \\[1em]
  {\large June 19, 2026}
\end{center}

\vspace{1.5em}

## Abstract

This report applies unsupervised learning to map the political and attitudinal landscape of 30 European countries using the European Social Survey Round 11 (ESS R11, 2023/24). The unit of analysis is the country: 50,116 individual responses are first aggregated into a 30×19 matrix of country-level attitude means across five thematic blocks — institutional trust, political satisfaction, immigration attitudes, wellbeing, and political positioning. Principal Component Analysis (PCA) reduces this matrix to a low-dimensional representation in which a single dominant axis, explaining 56.5% of total variance, cleanly separates high-trust Western European democracies from lower-trust Eastern and Balkan countries. K-Means clustering (k=4, chosen for substantive interpretability over the statistically optimal k=2) and hierarchical clustering (Ward's D2) produce four coherent country groups that largely reproduce known political geography while revealing some surprising cross-regional alignments. Both methods agree on the assignment of 26 out of 30 countries. Italy, the reference country for this project, sits firmly in the *Sceptical Middle* cluster alongside Spain, France, Great Britain, Poland, and eight others — countries with moderate trust, moderate immigration openness, and broadly centrist political self-placement.

---

## 1. Problem Statement and Dataset Description

Report 1 established that *where a respondent lives* is by far the strongest predictor of immigration attitudes, adding AUC +0.054 when country fixed effects enter the logistic model. That finding raises a natural follow-up: if countries differ this much, what does that variation look like across a broader set of attitudes? This report treats it as an unsupervised problem — no label to predict, no pre-defined typology to impose — and asks whether coherent country clusters emerge from the data themselves.

### Dataset

The data source is again the **European Social Survey, Round 11** (ESS R11, edition 04_1), covering 30 European countries surveyed between 2022 and 2024. For Report 2, the analytical unit shifts from the individual respondent to the **country**. The 50,116 individual responses are aggregated into country means, yielding a **30×19 matrix** — 30 rows (countries) and 19 columns (attitude variables).

**Variable selection.** Nineteen variables spanning five thematic blocks were selected to characterize the political soul of each country:

| Block | Variables |
|---|---|
| A — Institutional Trust | `trstprl` (parliament), `trstlgl` (legal system), `trstplc` (police), `trstplt` (politicians), `trstprt` (parties) |
| B — Political Satisfaction | `stfgov` (government), `stfdem` (democracy), `stfeco` (economy), `stfhlth` (health services) |
| C — Immigration Attitudes | `imsmetn` (same-ethnicity immigrants), `imdfetn` (different-ethnicity immigrants), `imbgeco` (immigration good for economy, 0–10), `imwbcnt` (immigrants make country better, 0–10) |
| D — Wellbeing & Social | `happy` (happiness, 0–10), `ppltrst` (social trust), `sclmeet` (social meetings frequency) |
| E — Political Positioning | `lrscale` (left-right, 0–10), `polintr` (political interest, 1–4), `euftf` (EU unification support, 0–10) |

**Missing data handling.** ESS uses scale-specific refusal/don't-know codes (77/88/99 for 0–10 scales; 7/8/9 for 1–4 scales). All such codes were recoded to NA before aggregation. Country means were then computed with `na.rm = TRUE`. The resulting 30×19 matrix is complete — no country has a missing mean for any variable.

**Standardization.** Because the variables operate on different scales (0–10, 1–4, 1–7), all 19 variables were standardized to zero mean and unit variance before PCA. This ensures that variance differences between items reflect genuine attitudinal spread rather than measurement unit artifacts.

---

## 2. Key Findings

1. **A single latent dimension captures over half of Europe's attitudinal variance.** PC1 explains 56.5% of total variance. It is a unified axis of institutional trust and political satisfaction — countries score either consistently high or consistently low across all these items simultaneously. PC2 (15.6%) captures a secondary, orthogonal dimension driven primarily by immigration restrictionism and its opposition to EU integration enthusiasm.

2. **Four coherent country clusters emerge and largely reproduce known political geography.** The 30 countries group into: a high-trust Nordic/Alpine cluster (CH, NO, FI, SE, IS, NL, AT, BE, DE, IE); a distrust-dominant Eastern fringe cluster (BG, HR, LV, UA); a restrictionist outlier cluster with uniquely illiberal immigration attitudes (HU, SK, CY, GR); and a broad Sceptical Middle cluster that contains most of Western and Southern Europe, including Italy (ES, FR, GB, EE, IL, IT, LT, ME, PL, PT, RS, SI).

3. **Immigration attitudes and EU enthusiasm define a *second* dimension that cuts across the trust axis.** The four countries with the most restrictionist immigration attitudes (HU, SK, CY, GR) are not the lowest-trust countries — they have moderate trust — but they sit at the extreme positive end of PC2, driven by `imsmetn` and `imdfetn` loadings. The Nordic cluster, highest on trust, has the most permissive immigration attitudes, pulled to the negative PC2 pole by `imbgeco` and `imwbcnt`.

4. **Italy occupies the precise centre of the Sceptical Middle.** With PC1 = +1.23 and PC2 = +0.95, Italy sits in the mildly low-trust, mildly restrictionist quadrant — not an outlier on any dimension. Both K-Means (k=4) and hierarchical (Ward's D2) assign Italy to the same cluster, and Italy's cluster peers (France, Spain, Great Britain, Poland) form a recognisable grouping of large Western and Southern European democracies with historically moderate but not extreme political temperatures.

5. **Two independent clustering methods agree on 26 out of 30 country assignments, confirming structural robustness.** The four countries that switch clusters between methods (IE, HR, CY, GR) are all genuinely boundary cases — their substantive ambiguity is informative, not a failure. Ireland sits between the high-trust Nordic cluster and the Sceptical Middle; Croatia and the CY/GR pair float between their respective assignment groups.

---

## 3. Analysis

### 3.1 Data Preparation and Country-Level Aggregation

The raw ESS R11 dataset (50,116 individuals × 691 variables) was subset to the 19 attitude variables, cleaned of ESS-specific missing codes, and aggregated to 30 country means. The result is a balanced 30×19 matrix with no missing cells — the input for all subsequent analysis.

\needspace{22\baselineskip}
### 3.2 Principal Component Analysis

#### 3.2.1 Scree Plot and Variance Decomposition

PCA was applied to the standardized 30×19 matrix. Figure 1 shows the scree plot with individual and cumulative variance for the first ten components.

![Figure 1 — PCA Scree Plot: Variance Explained by Component](../figures/unsupervised-p1-scree.png)
*Figure 1. Bars show each PC's individual share of total variance; the dashed line shows cumulative variance. ESS Round 11, 30 countries × 19 attitude variables.*

The drop from PC1 (56.5%) to PC2 (15.6%) is the defining feature of this scree plot — a 40-point drop, unusually large for social science data. It signals that Europe's country-level attitudes are not organized along many roughly equal dimensions; they share one overwhelmingly dominant structure. PC1 alone explains more variance than PC2 through PC10 combined. The two-component solution (PC1 + PC2 = 72.1%) captures the bulk of the structure. Adding PC3 brings this to 78.3%; subsequent components each contribute less than 5% and are not retained for clustering.

\needspace{20\baselineskip}

#### 3.2.2 Loading Plot: What Each Component Measures

Figure 2 shows the loading plot — arrow directions indicate each variable's alignment with the two components, and arrow length indicates contribution strength.

![Figure 2 — PCA Loading Plot: Variable Contributions to PC1 and PC2](../figures/unsupervised-p3-loadings.png)
*Figure 2. Each arrow represents one of 19 attitude variables, colored by thematic block. Arrow direction = alignment with PC1 (horizontal) and PC2 (vertical). Arrow length = loading magnitude. ESS Round 11.*

**PC1 — The Trust and Satisfaction Axis.** The loadings table below shows that PC1 is entirely and coherently dominated by institutional trust and political/economic satisfaction. All five trust variables and all four satisfaction variables load in the same direction (negatively on PC1), meaning they move together across countries — if a country has high parliamentary trust, it almost certainly also has high trust in politicians, parties, and the legal system, and is simultaneously more satisfied with its democracy and economy. The immigration evaluative variables (`imbgeco`, `imwbcnt`) also load negatively on PC1, suggesting that countries with stronger institutions also view immigration more favourably in absolute terms. The variables loading positively on PC1 — `polintr` and, weakly, `lrscale` — indicate that high-distrust countries tend to have somewhat higher political interest (possibly reflecting alienation-driven engagement) and slightly more right-leaning electorates.

| Variable | PC1 | PC2 | PC3 |
|---|---|---|---|
| `stfdem` | −0.286 | +0.117 | −0.008 |
| `trstprl` | −0.285 | +0.146 | +0.096 |
| `ppltrst` | −0.285 | −0.014 | −0.156 |
| `trstplt` | −0.273 | +0.186 | +0.076 |
| `trstprt` | −0.273 | +0.187 | +0.074 |
| `trstlgl` | −0.266 | +0.164 | −0.017 |
| `happy` | −0.266 | −0.017 | −0.111 |
| `trstplc` | −0.254 | +0.097 | +0.030 |
| `stfeco` | −0.252 | +0.158 | −0.009 |
| `polintr` | +0.248 | +0.044 | +0.155 |
| `imwbcnt` | −0.229 | −0.289 | −0.086 |
| `stfhlth` | −0.223 | −0.040 | −0.153 |
| `imbgeco` | −0.219 | −0.325 | −0.114 |
| `stfgov` | −0.204 | +0.276 | +0.177 |
| `imdfetn` | +0.199 | +0.390 | −0.157 |
| `imsmetn` | +0.145 | +0.402 | +0.185 |
| `sclmeet` | −0.140 | −0.259 | +0.303 |
| `lrscale` | +0.049 | +0.152 | −0.829 |
| `euftf` | +0.010 | −0.401 | −0.061 |

*Table 1. PC loadings for all 19 variables, sorted by absolute PC1 loading. Positive PC1 loadings = direction of low-trust/high-distrust countries.*

**PC2 — The Immigration Restrictionism vs. EU Enthusiasm Axis.** PC2 is defined by a sharp contrast: `imsmetn` (+0.402) and `imdfetn` (+0.390) pull one way — toward restrictionist attitudes on immigrant levels — while `euftf` (−0.401) and the immigration economic evaluations `imbgeco` (−0.325) and `imwbcnt` (−0.289) pull the other. A country with a high PC2 score is both more restrictionist about *levels* of immigration and less enthusiastic about EU integration. A country with a low PC2 score welcomes immigration economically and supports deeper EU unification. This axis is perpendicular to the trust axis — it captures a dimension of political culture not reduced to institutional confidence.

**PC3 — The Left-Right Positioning Axis.** PC3 loads almost entirely on `lrscale` (−0.829) and explains only 6.2% of variance. The average left-right position of a country's electorate is largely orthogonal to trust and immigration attitudes — confirming that the left-right dimension, while a strong individual-level predictor in Report 1, does not define national attitudinal clusters.

\needspace{20\baselineskip}

#### 3.2.3 Country Positions in PC Space

Figure 3 maps all 30 countries in the PC1–PC2 plane. Italy is highlighted in red.

![Figure 3 — Country Positions in PC1–PC2 Space](../figures/unsupervised-p2-pca-scores.png)
*Figure 3. Each point represents one European country. The horizontal axis is PC1 (institutional trust/satisfaction); the vertical axis is PC2 (immigration restrictionism vs. EU enthusiasm). Italy (IT) highlighted in red. ESS Round 11.*

The plot is remarkably structured. From left (most trusting) to right (least trusting), the PC1 axis produces almost a perfect political geography: Switzerland and Norway at the far left, Ukraine and Bulgaria at the far right. The PC2 axis breaks countries out of this trust gradient in revealing ways. Hungary (HU) sits high and to the right — high distrust *and* high restrictionism — while Iceland (IS) and Spain (ES) sit low and to the centre-left, reflecting immigration permissiveness and EU enthusiasm. Germany (DE), Belgium (BE) and Iceland (IS) are clustered tightly at negative PC1 values with near-zero PC2, suggesting they are uniformly high-trust without a strong secondary attitudinal signature.

Italy (PC1 = +1.23, PC2 = +0.95) sits in the upper-right quadrant: slightly below-average on trust, slightly above-average on immigration restrictionism. It shares a similar PC1 position with France (+0.41) and Great Britain (+0.41), but sits higher on PC2 — more restrictionist on immigration than either peer.

---

\needspace{22\baselineskip}
### 3.3 Cluster Selection: K Means

#### 3.3.1 Elbow and Silhouette Diagnostics

Clustering was performed on the first three PC scores (which together account for 78.3% of variance). Figures 4 and 5 show the within-cluster sum of squares (WSS) elbow curve and average silhouette width for k=2 through k=6.

![Figure 4 — K-Means Elbow Curve](../figures/unsupervised-p4-elbow.png)
*Figure 4. Total within-cluster sum of squares for k=2 to k=6. Clustering on the first three PC scores. ESS Round 11, 30 countries.*

![Figure 5 — Average Silhouette Width by Number of Clusters](../figures/unsupervised-p5-silhouette.png)
*Figure 5. Average silhouette width for k=2 to k=6. Higher values indicate better cluster separation. ESS Round 11, 30 countries.*

The WSS elbow (Figure 4) shows a relatively gradual decline — there is no sharp single elbow point, which is common with only 30 observations. The curve bends most noticeably between k=2 and k=3, and again more gently between k=3 and k=4. The silhouette plot (Figure 5) is unambiguous: k=2 achieves the highest average silhouette (0.441), after which the curve drops to 0.341 at k=3 and stabilises near 0.337 at k=4 before falling further.

**Choosing k=4 over k=2.** The statistical optimum is k=2. However, k=2 produces a 10-country "high-trust" cluster and a 20-country "everything else" cluster — a partition that merges Hungary and Ukraine with France and Italy, which is nearly uninterpretable for this research question. K=4 offers a silhouette value of 0.337 (only 0.10 below the optimum) but produces four substantively meaningful and politically coherent groups.

| k | WSS | Average Silhouette |
|---|---|---|
| 2 | 201.2 | 0.441 |
| 3 | 151.3 | 0.341 |
| **4** | **117.9** | **0.337** |
| 5 | 95.5 | 0.279 |
| 6 | 76.8 | 0.295 |

*Table 2. K-Means evaluation metrics for k=2 to k=6. Final choice k=4 is highlighted.*

\needspace{20\baselineskip}
#### 3.3.2 K-Means Cluster Assignments (k=4)

Figure 6 shows the final four-cluster partition in the PC1–PC2 plane. Country membership is listed in Table 3.

![Figure 6 — K-Means Clustering (k=4) in PC1–PC2 Space](../figures/unsupervised-p6-kmeans-biplot.png)
*Figure 6. Each point = one European country, coloured by K-Means cluster membership. Clustering was performed on the first three PC scores. ESS Round 11.*

| Cluster | Countries (n) | Descriptive Label |
|---|---|---|
| 1 (dark blue) | BG, HR, LV, UA (n=4) | Distrust Fringe |
| 2 (red) | AT, BE, CH, DE, FI, IE, IS, NL, NO, SE (n=10) | High-Trust Core |
| 3 (orange) | EE, ES, FR, GB, IL, IT, LT, ME, PL, PT, RS, SI (n=12) | Sceptical Middle |
| 4 (light blue) | CY, GR, HU, SK (n=4) | Restrictionist Outliers |

*Table 3. K-Means cluster membership (k=4). Descriptive labels assigned by the author based on cluster profile inspection.*

The four clusters have clear and distinct political identities:

- **Cluster 2 — High-Trust Core.** The Nordic and Alpine countries plus the Benelux, Germany, and Ireland. These countries sit far to the negative end of PC1, meaning they score significantly above average on every trust and satisfaction item. Switzerland (PC1 = −6.12) and Norway (PC1 = −6.11) anchor this cluster at the extreme.

- **Cluster 1 — Distrust Fringe.** Bulgaria, Croatia, Latvia, and Ukraine — four countries with the most extreme PC1 scores in the positive direction. Their common thread is not geographic proximity but a shared experience of institutional weakness: low parliamentary trust (cluster mean `trstprl` = 2.73, against the sample range of roughly 2–6.5), very low satisfaction with democracy (`stfdem` = 3.79), and the lowest happiness scores in the dataset (`happy` = 6.72). Ukraine's position (PC1 = +4.99, PC2 = −4.10) is particularly interesting: it is the most distrustful country in the sample while simultaneously showing the most permissive immigration attitudes — a position that makes substantive sense given its political history.

- **Cluster 4 — Restrictionist Outliers.** Hungary, Slovakia, Cyprus, and Greece. What defines this cluster is not especially low trust (their trust scores are moderate, broadly similar to Cluster 3) but an extreme position on the PC2 axis driven by immigration restrictionism. Hungary (PC2 = +5.01) and Slovakia (PC2 = +3.16) are the most restrictionist countries in the entire dataset on the `imsmetn` and `imdfetn` items, and both show the lowest scores on `imbgeco` (economic assessment of immigration) and `euftf` (EU enthusiasm) — the defining negative poles of PC2.

- **Cluster 3 — Sceptical Middle.** The largest and most heterogeneous cluster, spanning 12 countries including Italy, France, Spain, Great Britain, Poland, Estonia, Israel, and several Balkan countries. These countries share moderate-to-low trust, moderate economic satisfaction, and immigration attitudes that are neither as open as the Nordic cluster nor as restrictive as Cluster 4. Their within-cluster diversity is precisely why the k=2 solution collapses them into a single meaningless block.

---

\needspace{22\baselineskip}
### 3.4 Hierarchical Clustering

Hierarchical clustering was fitted independently of PCA — on the full standardized 19-variable matrix rather than on PC scores — using Euclidean distances and Ward's D2 linkage, which minimizes total within-cluster variance at each merge. Figure 7 shows the resulting dendrogram cut at k=4.

![Figure 7 — Hierarchical Clustering Dendrogram (Ward's D2, k=4)](../figures/unsupervised-p7-dendrogram.png)
*Figure 7. Dendrogram of the 30-country hierarchical clustering solution. Branches are colored by the four-cluster assignment. The dashed horizontal line marks the cut height for k=4. ESS Round 11, 30 countries × 19 attitude variables, Euclidean distance.*

The dendrogram reveals the merge structure clearly. The first major branch separates the nine Western/Nordic countries (hierarchical Cluster 1: AT, BE, CH, DE, FI, IS, NL, NO, SE) from the rest at a height of approximately 21 — a very large jump that confirms how different these countries are from the others. Within this branch, Switzerland, Finland, and Norway merge first (lowest internal distances), then the Benelux and German-speaking group joins. Ireland, which in K-Means was assigned to the high-trust cluster, merges with the Sceptical Middle group in the hierarchical solution — this is one of the four disagreements between methods.

The remaining 21 countries split into the Sceptical Middle (hierarchical Cluster 3), the HU+SK pair (Cluster 4), and a five-country fringe — BG, CY, GR, LV, UA (Cluster 2). Notably, CY and GR join the Eastern distrust group rather than Hungary and Slovakia: their trust scores are moderate; it is their immigration restrictionism, not their overall attitude profile, that makes them outliers.

**Method agreement.** 26 out of 30 countries receive the same cluster assignment from both methods (matching greedy best-assignment). The four disagreements — IE, HR, CY, GR — are all genuine border cases. Ireland consistently sits on the boundary between the high-trust Nordic group and the Sceptical Middle. Croatia sits between the Eastern fringe and the Sceptical Middle. Cyprus and Greece sit between the Mediterranean/restrictionist Cluster 4 and the Eastern fringe.

| Assignment | Count |
|---|---|
| Agreed (same cluster both methods) | 26 / 30 |
| Disagreed (boundary cases: IE, HR, CY, GR) | 4 / 30 |

*Table 4. K-Means vs. Hierarchical clustering agreement across 30 countries.*

---

\needspace{22\baselineskip}
### 3.5 Cluster Profile Heatmap

Figure 8 shows the standardized cluster means for all 19 variables across the four K-Means clusters. Each cell shows the cluster's z-score relative to the cross-country mean.

![Figure 8 — Cluster Attitude Profiles: Standardized Means](../figures/unsupervised-p8-profile-heatmap.png)
*Figure 8. Each cell shows the standardized mean (z-score) for that variable in that cluster, where the reference is the overall cross-country mean. Blue = above average; red = below average. ESS Round 11.*

The heatmap makes the cluster identities visually immediate:

- **Cluster 1 (Distrust Fringe):** uniformly deep red across all trust and satisfaction rows — `trstprl` z = −1.52, `trstlgl` z = −1.49, `stfgov` z = −1.42. These countries score well below average on every institution-related variable. The only dimension where they are not below average is `euftf` (+0.30), consistent with a pattern of aspiration toward European integration despite deep domestic institutional failure.

- **Cluster 2 (High-Trust Core):** uniformly deep blue across all trust and satisfaction items, and notably positive on `imbgeco` (+0.80) and `imwbcnt` (+0.84), reflecting that pro-immigration economic views are tightly linked to institutional confidence. The cluster is mildly negative on `imsmetn` (−0.57) and `imdfetn` (−0.74), confirming the most permissive immigration level preferences.

- **Cluster 3 (Sceptical Middle):** faded colours throughout — near-zero z-scores on almost every variable. This confirms the cluster's status as the "average European country" benchmark. No variable stands out strongly, either positive or negative. Italy's position within this cluster is substantively appropriate: not exceptional on any dimension.

- **Cluster 4 (Restrictionist Outliers):** the most distinctive profile on the immigration rows. `imsmetn` z = +1.62 and `imdfetn` z = +1.72 are the two most extreme positive values in the entire heatmap — more than 1.5 standard deviations above the cross-country mean. Simultaneously, `imbgeco` z = −1.76 is the most extreme negative value in the heatmap, reflecting that Cluster 4 countries not only want fewer immigrants but also view immigration as economically harmful, while the EU enthusiasm score (`euftf` z = −0.80) confirms a pattern of Euroscepticism. Social isolation is also present: `sclmeet` z = −1.37 is the lowest social meeting frequency in the dataset.

---

\needspace{22\baselineskip}
### 3.6 Full Biplot and Italy's Position

Figure 9 is the centrepiece visualization — a biplot that overlays country scores and variable loadings in the PC1–PC2 plane, with countries coloured by cluster.

![Figure 9 — PCA Biplot: Country Clusters and Attitude Dimensions](../figures/unsupervised-p9-biplot.png)
*Figure 9. Full biplot combining country positions (colored points) and variable loadings (arrows, colored by thematic block). The horizontal axis is PC1 (trust/satisfaction); the vertical axis is PC2 (immigration restrictionism vs. EU enthusiasm). ESS Round 11.*

The biplot brings the entire analysis into one frame. The trust block arrows (dark blue) all point strongly to the left, confirming that Cluster 2 countries anchor that direction. The immigration level arrows (`imsmetn`, `imdfetn`, red) point upper-right toward Hungary and Slovakia. The EU enthusiasm arrow (`euftf`, orange) points straight down, toward Iceland and Spain. The social meeting arrow (`sclmeet`, light blue) points lower-left, consistent with the Nordic cluster's higher social participation.

Italy sits in the centre-right region of the biplot, equidistant from the extreme arrows and surrounded closely by France, Poland, Estonia, and Lithuania. Its closeness to the origin on both axes is the geometric expression of the "average European democracy" characterization.

---

## 4. Theoretical Background

### Principal Component Analysis

PCA is a linear dimensionality reduction technique that transforms a set of possibly correlated variables into a smaller set of uncorrelated linear combinations — the principal components — ordered by the amount of variance they explain. Formally, given a standardized data matrix **X** of dimension n × p, PCA finds a sequence of directions (loading vectors) **φ**₁, **φ**₂, ... such that the projected scores **z** = **Xφ** have maximum variance subject to the constraint that each loading vector has unit length and is orthogonal to all previous ones.

The variance explained by each PC is the corresponding eigenvalue of the covariance matrix of **X**, divided by the total variance (sum of all eigenvalues). The scree plot displays these eigenvalues in descending order; a sharp elbow indicates that the first few components capture the dominant structure.

Standardization prior to PCA is essential when variables are on different scales, as it ensures that each variable contributes equally to the total variance. Without it, variables with larger numerical ranges would dominate the first PC purely due to unit differences rather than substantive information content.

### K-Means Clustering

K-Means partitions n observations into k clusters by minimizing the total within-cluster sum of squares (WSS). The algorithm alternates between two steps: (1) assign each observation to the nearest centroid in Euclidean distance; (2) recompute each centroid as the mean of its assigned observations. This iterates until convergence. Because K-Means can converge to local optima, the analysis used `nstart = 100` — fitting 100 random starts and retaining the partition with the lowest WSS.

K-Means is applied here to the first three PC scores rather than the raw 19-variable matrix, for two reasons. First, PCA has already removed multicollinearity; distances in PC space are more meaningful than distances in a space of correlated variables. Second, the elbow and silhouette diagnostics are cleaner on a noise-reduced, three-dimensional input.

Silhouette width is the primary model selection criterion. For each observation *i*, the silhouette coefficient is:

$$s_i = \frac{b_i - a_i}{\max(a_i, b_i)}$$

where $a_i$ is the average distance from *i* to all other points in its cluster, and $b_i$ is the average distance from *i* to all points in the nearest neighbouring cluster. A value close to 1 indicates that *i* is well-matched to its own cluster and poorly matched to neighbours; a value near 0 indicates a borderline case; a negative value indicates possible misclassification.

### Hierarchical Clustering

Hierarchical clustering builds a full dendrogram by successively merging observations and clusters. Ward's D2 linkage is used here: at each step, the two clusters that produce the smallest increase in total within-cluster variance are merged. Ward's D2 tends to produce compact, roughly equal-sized clusters and is generally recommended for social science data where cluster size balance is expected.

Hierarchical clustering is run on the full standardized 19-variable matrix (not on PC scores) specifically to provide a methodologically independent robustness check. The fact that two methods — one operating in three-dimensional PC space, the other in 19-dimensional standardized space — produce agreement on 26 of 30 countries strengthens the claim that the four-cluster structure is genuine rather than an artifact of a particular algorithmic choice.

---

## 5. Conclusions

This report set out to map the political and attitudinal landscape of 30 European countries using unsupervised methods on ESS Round 11 data. Five key findings emerged.

**Finding 1 — A single dominant trust axis explains the bulk of Europe's attitudinal variation.** PC1 captures 56.5% of total variance, an unusually large share for a social science PCA. It reflects a unified latent structure in which institutional trust, political satisfaction, social trust, and happiness move together — countries are not high on one and low on another. This finding has direct implications for Report 1: the country dummy effects in the logistic regression model (which ranged from −1.14 for Sweden to +2.54 for Hungary in log-odds) are largely tracing this first principal component. Country of residence predicts immigration attitudes so powerfully in part because it captures position on a deep, cross-domain latent dimension.

**Finding 2 — Four coherent country clusters emerge and are robust across two independent methods.** The Nordic/Alpine cluster, the Distrust Fringe, the Sceptical Middle, and the Restrictionist Outliers are all reproducible with K-Means and Ward's D2. With 26/30 countries in agreement, the four-cluster picture is not an artifact of method or scale choice. The four disagreements (IE, HR, CY, GR) are informative border cases, not failures.

**Finding 3 — Immigration attitudes define a second independent dimension of European political culture.** PC2's structure — restrictionist immigration preferences at one pole, permissive economic attitudes toward immigration and EU enthusiasm at the other — is orthogonal to the trust axis. The Restrictionist Outliers (HU, SK, CY, GR) are not the most distrustful countries; they are the most anti-immigration ones, driven by a distinct dimension of political culture. This finding connects to Report 1's result that left-right positioning and EU enthusiasm were the two strongest individual-level predictors: the country-level equivalent of those individual predictors is precisely what PC2 captures.

**Finding 4 — Italy is a confirmed member of the Sceptical Middle, close to France, Spain, and Great Britain.** With PC1 = +1.23 and PC2 = +0.95, Italy sits exactly where the profile heatmap predicts — near-average on trust, slightly above average on immigration restrictionism. Both clustering methods agree. Italy's cluster peers are the large, historically centrist Western and Southern European democracies. Italy is not an outlier on any dimension in the attitudinal space, which is consistent with its mid-table position on restrictionism in Report 1 (47.3% restrictionist, close to the 30-country average).

**Finding 5 — The two clustering methods agree on 26 of 30 assignments, confirming structural robustness.** This near-unanimous agreement is the key robustness check. It rules out the concern that the four-cluster structure is an artifact of K-Means' sensitivity to initialization or PC score input. The structure is visible both in the dimensionality-reduced PC space and in the raw 19-variable standardized space.

---

## Appendix — R Code

The following code is fully reproducible. Setting the working directory to the project root and sourcing the script will regenerate all results and figures reported in this paper.

```r
# =============================================================================
# REPORT 2 - UNSUPERVISED LEARNING
# Mapping Europe's Political Soul
# ESS Round 11 (ESS11e04_1.csv)
# Statistical Learning | Prof. Silvia Salini | University of Milan
# =============================================================================

# ── STEP 1: Environment Setup ─────────────────────────────────────────────────

# Install required packages (run once for reproducibility, then comment out)
# install.packages(c("tidyverse", "factoextra", "cluster", "ggrepel", "dendextend"))

library(tidyverse)    # data wrangling (also loads ggplot2)
library(factoextra)   # PCA visualization: fviz_eig, fviz_pca_biplot, fviz_nbclust
library(cluster)      # silhouette scores
library(ggrepel)      # non-overlapping country labels on biplots
library(dendextend)   # colored dendrograms

# Set working directory to project root (adjust path if needed, or open via .Rproj)
setwd("d:/University/Master's Degree/University of Milan/1st Year/Machine Learning & Statistical Learning/Statistical Learning Module/Project")

# Prevent Rplots.pdf creation in non-interactive sessions
pdf(NULL)

# Load the dataset
ess_raw_50k <- read.csv("data/ESS11e04_1.csv")

# Confirm load
cat("Raw Dimensions:", dim(ess_raw_50k), "\n")          # Expect 50116 rows x 691 columns
cat("Number of Countries:", length(unique(ess_raw_50k$cntry)), "\n")   # Expect 30


# ── STEP 2: Variable Selection and Country-Level Aggregation ──────────────────
#
# Unit of analysis: 30 European countries.
# We convert the 50k individual-level dataset into a 30 x 19 matrix of
# country-level attitude means, then apply PCA and clustering to those means.
#
# 19 variables organized into 5 thematic blocks:
#   Block A (Institutional Trust): trstprl, trstlgl, trstplc, trstplt, trstprt
#   Block B (Political Satisfaction): stfgov, stfdem, stfeco, stfhlth
#   Block C (Immigration Attitudes): imsmetn, imdfetn, imbgeco, imwbcnt
#   Block D (Wellbeing & Social): happy, ppltrst, sclmeet
#   Block E (Political Positioning): lrscale, polintr, euftf
#
# Scale notes:
#   0-10 scale variables  → Refusal=77, Don't know=88, No answer=99
#   1-4 short-scale vars  → Refusal=7,  Don't know=8,  No answer=9

attitude_vars <- c(
  # Block A — Institutional Trust (0-10)
  "trstprl",   # Trust in country's parliament
  "trstlgl",   # Trust in the legal system
  "trstplc",   # Trust in the police
  "trstplt",   # Trust in politicians
  "trstprt",   # Trust in political parties
  # Block B — Political Satisfaction (0-10)
  "stfgov",    # Satisfaction with the national government
  "stfdem",    # Satisfaction with the way democracy works
  "stfeco",    # Satisfaction with the state of economy in country
  "stfhlth",   # Satisfaction with the state of health services in country
  # Block C — Immigration Attitudes (mixed scales)
  "imsmetn",   # Allow many/few immigrants of same race/ethnic group (1-4)
  "imdfetn",   # Allow many/few immigrants of different race/ethnic group (1-4)
  "imbgeco",   # Immigration good or bad for economy (0-10)
  "imwbcnt",   # Immigrants make country a better or worse place (0-10)
  # Block D — Wellbeing & Social (0-10 / 1-7)
  "happy",     # How happy are you (0-10)
  "ppltrst",   # Most people can be trusted or not (0-10)
  "sclmeet",   # How often socially meet with friends, relatives, colleagues (1-7)
  # Block E — Political Positioning
  "lrscale",   # Placement on left-right scale (0-10)
  "polintr",   # How interested in politics (1-4)
  "euftf"      # EU unification: go further or not (0-10)
)

# Subset raw data to country + 19 attitude variables
ess_subset_attitudes <- ess_raw_50k[, c("cntry", attitude_vars)]
cat("\nSubset dimensions:", dim(ess_subset_attitudes), "\n")


# ── STEP 2 (cont.): Per-Variable NA Replacement ───────────────────────────────
#
# ESS uses different missing codes depending on the variable's scale.
# We NEVER apply a generic recode - we go variable by variable.
# Group 1: 0-10 scale → special codes are 77, 88, 99
# Group 2: 1-4 short scale → special codes are 7, 8, 9

codes_77_88_99 <- c(
  "trstprl", "trstlgl", "trstplc", "trstplt", "trstprt",  # Block A
  "stfgov",  "stfdem",  "stfeco",  "stfhlth",              # Block B
  "imbgeco", "imwbcnt",                                    # Block C (0-10 items only)
  "happy",   "ppltrst", "sclmeet",                         # Block D
  "lrscale", "euftf"                                       # Block E
)

ess_subset_attitudes[codes_77_88_99] <- lapply(ess_subset_attitudes[codes_77_88_99], function(x) {
  x[x %in% c(77, 88, 99)] <- NA
  x
})

# Group 2 — special codes are 7, 8, 9
codes_7_8_9 <- c(
  "imsmetn", "imdfetn",   # Block C: restrictionism items (1-4)
  "polintr"               # Block E: political interest (1-4)
)

ess_subset_attitudes[codes_7_8_9] <- lapply(ess_subset_attitudes[codes_7_8_9], function(x) {
  x[x %in% c(7, 8, 9)] <- NA
  x
})


# ── STEP 2 (cont.): Valid Range Enforcement ───────────────────────────────────
#
# Belt-and-suspenders check: zero out anything still outside the documented valid range.

valid_ranges_attitudes <- list(
  trstprl = c(0, 10), trstlgl = c(0, 10), trstplc = c(0, 10),
  trstplt = c(0, 10), trstprt = c(0, 10), stfgov  = c(0, 10),
  stfdem  = c(0, 10), stfeco  = c(0, 10), stfhlth = c(0, 10),
  imsmetn = c(1, 4),  imdfetn = c(1, 4),  imbgeco = c(0, 10),
  imwbcnt = c(0, 10), happy   = c(0, 10), ppltrst = c(0, 10),
  sclmeet = c(1, 7),  lrscale = c(0, 10), polintr = c(1, 4),
  euftf   = c(0, 10)
)

for (var in names(valid_ranges_attitudes)) {
  lo <- valid_ranges_attitudes[[var]][1]
  hi <- valid_ranges_attitudes[[var]][2]
  ess_subset_attitudes[[var]][ess_subset_attitudes[[var]] < lo | ess_subset_attitudes[[var]] > hi] <- NA
}


# ── STEP 2 (cont.): Country-Level Aggregation ────────────────────────────────

country_attitude_means <- ess_subset_attitudes %>%
  group_by(cntry) %>%
  summarise(across(all_of(attitude_vars), ~ mean(.x, na.rm = TRUE)), .groups = "drop")

cat("\n── Country-level mean matrix (30 x 19) ──\n")
cat("Dimensions:", dim(country_attitude_means), "\n")
print(as.data.frame(country_attitude_means), digits = 3, row.names = FALSE)

# Check for any country with fully missing variable (should be none)
missing_country_means_check <- colSums(is.na(country_attitude_means[, -1]))
if (any(missing_country_means_check > 0)) {
  cat("\nWARNING: missing country means for:\n")
  print(missing_country_means_check[missing_country_means_check > 0])
} else {
  cat("\nNo fully missing country-variable cells. Matrix is complete.\n")
}


# ── Shared palette & theme (define ONCE here, used by all plots) ──────────────

CLR_LO <- "#74add1"   # muted blue  (low / negative pole)
CLR_HI <- "#d73027"   # red-orange  (high / positive pole)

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


# ── STEP 3: Principal Component Analysis (PCA) ───────────────────────────────

# Set row names to country codes (needed for biplot labels)
country_mean_matrix <- as.data.frame(country_attitude_means)
rownames(country_mean_matrix) <- country_mean_matrix$cntry
country_mean_matrix$cntry <- NULL

pca_attitude_model <- prcomp(country_mean_matrix, center = TRUE, scale. = TRUE)

# ── Variance explained ────────────────────────────────────────────────────────
pca_attitude_summary <- summary(pca_attitude_model)

cat("\n── PCA: Importance of Components ──\n")
print(pca_attitude_summary$importance[, 1:10])

pca_proportion_variance <- pca_attitude_summary$importance["Proportion of Variance", ]
pca_cumulative_variance  <- pca_attitude_summary$importance["Cumulative Proportion", ]

cat("\nPC1 variance explained:", round(pca_proportion_variance[1] * 100, 1), "%\n")
cat("PC2 variance explained:", round(pca_proportion_variance[2] * 100, 1), "%\n")
cat("PC3 variance explained:", round(pca_proportion_variance[3] * 100, 1), "%\n")
cat("PC1+PC2 cumulative:    ", round(pca_cumulative_variance[2] * 100, 1), "%\n")
cat("PC1+PC2+PC3 cumulative:", round(pca_cumulative_variance[3] * 100, 1), "%\n")

# ── Loadings (rotation matrix) ────────────────────────────────────────────────
cat("\n── PC1, PC2, and PC3 Loadings (all 19 variables) ──\n")
pca_loadings_df <- data.frame(
  variable = rownames(pca_attitude_model$rotation),
  PC1      = round(pca_attitude_model$rotation[, 1], 3),
  PC2      = round(pca_attitude_model$rotation[, 2], 3),
  PC3      = round(pca_attitude_model$rotation[, 3], 3)
)
pca_loadings_sorted_pc1 <- pca_loadings_df[order(abs(pca_loadings_df$PC1), decreasing = TRUE), ]
print(pca_loadings_sorted_pc1, row.names = FALSE)

# ── PC scores for each country (used for clustering) ─────────────────────────
pca_country_scores_df <- as.data.frame(pca_attitude_model$x)
pca_country_scores_df$cntry <- rownames(pca_country_scores_df)

cat("\n── PC1, PC2, and PC3 scores by country ──\n")
pca_country_scores_ordered <- pca_country_scores_df[order(pca_country_scores_df$PC1), c("cntry", "PC1", "PC2", "PC3")]
print(pca_country_scores_ordered, digits = 3, row.names = FALSE)

cat("\n── Italy's PC scores ──\n")
pca_italy_scores <- pca_country_scores_df[pca_country_scores_df$cntry == "IT", ]
cat("PC1:", round(pca_italy_scores$PC1, 3), "\n")
cat("PC2:", round(pca_italy_scores$PC2, 3), "\n")
cat("PC3:", round(pca_italy_scores$PC3, 3), "\n")


# ── PLOT 1: Scree Plot ────────────────────────────────────────────────────────

pca_scree_variance_df <- data.frame(
  PC         = paste0("PC", 1:length(pca_proportion_variance)),
  prop_var   = as.numeric(pca_proportion_variance) * 100,
  cumulative = as.numeric(pca_cumulative_variance) * 100
) %>%
  mutate(PC = factor(PC, levels = PC))

pca_scree_variance_top10 <- head(pca_scree_variance_df, 10)

p1 <- ggplot(pca_scree_variance_top10, aes(x = PC)) +
  geom_col(aes(y = prop_var, fill = prop_var), width = 0.65) +
  geom_line(aes(y = cumulative, group = 1), colour = "grey35",
            linewidth = 0.9, linetype = "dashed") +
  geom_point(aes(y = cumulative), colour = "grey35", size = 2.5) +
  geom_text(aes(y = prop_var + 0.8, label = paste0(round(prop_var, 1), "%")),
            size = 3.2, colour = "grey30") +
  scale_fill_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_y_continuous(
    name   = "Individual variance explained (%)",
    limits = c(0, 105),
    expand = expansion(mult = c(0, 0.02)),
    sec.axis = sec_axis(~ ., name = "Cumulative variance (%)")
  ) +
  labs(
    title    = "PCA Scree Plot - Country-Level Attitude Dimensions",
    subtitle = "Bars = individual variance; dashed line = cumulative variance",
    x        = NULL,
    caption  = "ESS Round 11 | 30 countries x 19 attitude variables"
  ) +
  theme_report() +
  theme(panel.grid.major.x = element_blank())

ggsave("figures/unsupervised-p1-scree.png", p1, width = 8, height = 5, dpi = 200, bg = "white")
print(p1)


# ── PLOT 2: PC Score Plot (countries in PC1-PC2 space, labelled) ──────────────

pca_pc1_axis_label <- paste0("PC1 (", round(pca_proportion_variance[1] * 100, 1), "% variance)")
pca_pc2_axis_label <- paste0("PC2 (", round(pca_proportion_variance[2] * 100, 1), "% variance)")

pca_country_scores_df$is_italy <- ifelse(pca_country_scores_df$cntry == "IT", "Italy", "Other")

p2 <- ggplot(pca_country_scores_df, aes(x = PC1, y = PC2, label = cntry)) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "grey70", linewidth = 0.4) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = "grey70", linewidth = 0.4) +
  geom_point(aes(colour = is_italy), size = 3.2) +
  geom_text_repel(
    size          = 3.5,
    fontface      = "bold",
    box.padding   = 0.4,
    point.padding = 0.3,
    segment.color = "grey60",
    segment.size  = 0.3,
    max.overlaps  = 30
  ) +
  scale_colour_manual(values = c("Italy" = CLR_HI, "Other" = CLR_LO),
                      guide = "none") +
  labs(
    title    = "Country Positions in PC1-PC2 Space",
    subtitle = "Each point = one of 30 European countries; IT highlighted in red",
    x        = pca_pc1_axis_label,
    y        = pca_pc2_axis_label,
    caption  = "ESS Round 11 | PCA on 19 country-level attitude means"
  ) +
  theme_report()

ggsave("figures/unsupervised-p2-pca-scores.png", p2, width = 9, height = 7, dpi = 200, bg = "white")
print(p2)


# ── PLOT 3: Loading Plot ──────────────────────────────────────────────────────

pca_loadings_plot_df <- data.frame(
  variable = rownames(pca_attitude_model$rotation),
  PC1      = pca_attitude_model$rotation[, 1],
  PC2      = pca_attitude_model$rotation[, 2]
)

attitude_block_labels <- c(
  trstprl = "A: Institutional Trust",  trstlgl = "A: Institutional Trust",
  trstplc = "A: Institutional Trust",  trstplt = "A: Institutional Trust",
  trstprt = "A: Institutional Trust",  stfgov  = "B: Political Satisfaction",
  stfdem  = "B: Political Satisfaction", stfeco = "B: Political Satisfaction",
  stfhlth = "B: Political Satisfaction", imsmetn = "C: Immigration Attitudes",
  imdfetn = "C: Immigration Attitudes",  imbgeco = "C: Immigration Attitudes",
  imwbcnt = "C: Immigration Attitudes",  happy   = "D: Wellbeing & Social",
  ppltrst = "D: Wellbeing & Social",     sclmeet = "D: Wellbeing & Social",
  lrscale = "E: Political Positioning",  polintr = "E: Political Positioning",
  euftf   = "E: Political Positioning"
)

attitude_block_palette <- c(
  "A: Institutional Trust"   = "#4575b4",
  "B: Political Satisfaction" = "#91bfdb",
  "C: Immigration Attitudes" = "#d73027",
  "D: Wellbeing & Social"    = "#74add1",
  "E: Political Positioning" = "#fc8d59"
)

pca_loadings_plot_df$block <- attitude_block_labels[pca_loadings_plot_df$variable]

p3 <- ggplot(pca_loadings_plot_df, aes(x = PC1, y = PC2, colour = block)) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "grey70", linewidth = 0.4) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = "grey70", linewidth = 0.4) +
  geom_segment(aes(x = 0, y = 0, xend = PC1, yend = PC2),
               arrow = arrow(length = unit(0.2, "cm"), type = "open"),
               linewidth = 0.8) +
  geom_text_repel(aes(label = variable),
                  size          = 3.2,
                  box.padding   = 0.35,
                  point.padding = 0.2,
                  segment.size  = 0.25,
                  max.overlaps  = 30) +
  scale_colour_manual(values = attitude_block_palette, name = "Block") +
  labs(
    title    = "PCA Loading Plot - Variable Contributions to PC1 and PC2",
    subtitle = "Arrow direction = variable's alignment with each component; length = contribution strength",
    x        = pca_pc1_axis_label,
    y        = pca_pc2_axis_label,
    caption  = "ESS Round 11 | 19 attitude variables"
  ) +
  theme_report() +
  theme(legend.position = "right")

ggsave("figures/unsupervised-p3-loadings.png", p3, width = 9, height = 7, dpi = 200, bg = "white")
print(p3)


# ── STEP 4: K-Means Clustering on PC Scores ──────────────────────────────────

pca_first_3_pc_scores <- pca_attitude_model$x[, 1:3]

cat("\n── K-Means: Testing k = 2 to 6 (elbow + silhouette) ──\n")


# ── PLOT 4: Elbow curve (WSS) ─────────────────────────────────────────────────

set.seed(77)
kmeans_within_ss_values <- sapply(2:6, function(k) {
  kmeans(pca_first_3_pc_scores, centers = k, nstart = 50, iter.max = 200)$tot.withinss
})

kmeans_elbow_evaluation_df <- data.frame(k = 2:6, wss = kmeans_within_ss_values)
cat("WSS by k:\n")
print(kmeans_elbow_evaluation_df, row.names = FALSE)

p4 <- ggplot(kmeans_elbow_evaluation_df, aes(x = k, y = wss)) +
  geom_line(colour = "grey50", linewidth = 0.8) +
  geom_point(aes(colour = wss), size = 4) +
  scale_colour_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_x_continuous(breaks = 2:6) +
  labs(
    title    = "K-Means Elbow Curve - Within-Cluster Sum of Squares",
    subtitle = "Clustering on first 3 PC scores | look for the elbow to select k",
    x        = "Number of clusters (k)",
    y        = "Total within-cluster SS",
    caption  = "ESS Round 11 | 30 countries"
  ) +
  theme_report() +
  theme(panel.grid.major.x = element_blank())

ggsave("figures/unsupervised-p4-elbow.png", p4, width = 7, height = 5, dpi = 200, bg = "white")
print(p4)


# ── PLOT 5: Silhouette scores ─────────────────────────────────────────────────

set.seed(77)
kmeans_silhouette_values <- sapply(2:6, function(k) {
  km  <- kmeans(pca_first_3_pc_scores, centers = k, nstart = 50, iter.max = 200)
  sil <- silhouette(km$cluster, dist(pca_first_3_pc_scores))
  mean(sil[, 3])
})

kmeans_silhouette_evaluation_df <- data.frame(k = 2:6, avg_silhouette = kmeans_silhouette_values)
cat("\nAverage silhouette width by k:\n")
print(kmeans_silhouette_evaluation_df, row.names = FALSE, digits = 4)

p5 <- ggplot(kmeans_silhouette_evaluation_df, aes(x = k, y = avg_silhouette)) +
  geom_line(colour = "grey50", linewidth = 0.8) +
  geom_point(aes(colour = avg_silhouette), size = 4) +
  scale_colour_gradient(low = CLR_LO, high = CLR_HI, guide = "none") +
  scale_x_continuous(breaks = 2:6) +
  labs(
    title    = "Average Silhouette Width by Number of Clusters",
    subtitle = "Higher = better cluster separation | peak k = optimal choice",
    x        = "Number of clusters (k)",
    y        = "Average silhouette width",
    caption  = "ESS Round 11 | 30 countries"
  ) +
  theme_report() +
  theme(panel.grid.major.x = element_blank())

ggsave("figures/unsupervised-p5-silhouette.png", p5, width = 7, height = 5, dpi = 200, bg = "white")
print(p5)


# ── Select optimal k and fit final K-Means ────────────────────────────────────

kmeans_statistical_optimal_k <- kmeans_silhouette_evaluation_df$k[which.max(kmeans_silhouette_evaluation_df$avg_silhouette)]
kmeans_interpretive_k        <- 4
kmeans_final_k               <- kmeans_interpretive_k

cat("\n── K-Means k selection ──\n")
cat("Statistical optimum (max silhouette):", kmeans_statistical_optimal_k,
    "| silhouette =", round(max(kmeans_silhouette_values), 4), "\n")
cat("Interpretive choice (substantive granularity): k =", kmeans_interpretive_k,
    "| silhouette =", round(kmeans_silhouette_values[kmeans_silhouette_evaluation_df$k == kmeans_interpretive_k], 4), "\n")
cat("Using k =", kmeans_final_k, "for cluster characterization.\n")

set.seed(77)
kmeans_final_fit <- kmeans(pca_first_3_pc_scores,
                   centers  = kmeans_final_k,
                   nstart   = 100,
                   iter.max = 200)

pca_country_scores_df$km_cluster <- factor(kmeans_final_fit$cluster)

cat("\n── K-Means cluster assignment ──\n")
kmeans_country_assignments_df <- pca_country_scores_df[order(pca_country_scores_df$km_cluster, pca_country_scores_df$cntry),
                            c("cntry", "km_cluster", "PC1", "PC2", "PC3")]
print(kmeans_country_assignments_df, digits = 3, row.names = FALSE)

cat("\n── Italy's K-Means cluster ──\n")
kmeans_italy_cluster <- pca_country_scores_df[pca_country_scores_df$cntry == "IT", "km_cluster"]
cat("Italy is in K-Means cluster:", as.character(kmeans_italy_cluster), "\n")

cat("\n── Countries per K-Means cluster ──\n")
kmeans_countries_by_cluster <- split(pca_country_scores_df$cntry, pca_country_scores_df$km_cluster)
for (cl in names(kmeans_countries_by_cluster)) {
  cat("Cluster", cl, ":", paste(sort(kmeans_countries_by_cluster[[cl]]), collapse = ", "), "\n")
}


# ── PLOT 6: K-Means biplot ────────────────────────────────────────────────────

cluster_colors_palette <- c("#4575b4", "#d73027", "#fc8d59", "#74add1", "#1a9850")[1:kmeans_final_k]

p6 <- ggplot(pca_country_scores_df, aes(x = PC1, y = PC2, colour = km_cluster, label = cntry)) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "grey70", linewidth = 0.4) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = "grey70", linewidth = 0.4) +
  geom_point(size = 4.5, alpha = 0.9) +
  geom_text_repel(
    size          = 3.5,
    fontface      = "bold",
    box.padding   = 0.45,
    point.padding = 0.35,
    segment.color = "grey55",
    segment.size  = 0.35,
    max.overlaps  = 30
  ) +
  scale_colour_manual(
    values = cluster_colors_palette,
    name   = paste0("K-Means\ncluster (k=", kmeans_final_k, ")")
  ) +
  labs(
    title    = paste0("K-Means Clustering (k=", kmeans_final_k, ") in PC1-PC2 Space"),
    subtitle = "Each point = one European country; colours = cluster membership",
    x        = pca_pc1_axis_label,
    y        = pca_pc2_axis_label,
    caption  = "ESS Round 11 | Clustering on first 3 PC scores"
  ) +
  theme_report() +
  theme(legend.position = "right")

ggsave("figures/unsupervised-p6-kmeans-biplot.png", p6,
       width = 9, height = 7, dpi = 200, bg = "white")
print(p6)


# ── STEP 5: Hierarchical Clustering ──────────────────────────────────────────

scaled_country_attitudes_matrix <- scale(country_mean_matrix)
hierarchical_distance_matrix    <- dist(scaled_country_attitudes_matrix, method = "euclidean")
hierarchical_clustering_fit     <- hclust(hierarchical_distance_matrix, method = "ward.D2")

cat("\n── Hierarchical Clustering (Ward's D2) ──\n")
cat("Method:", hierarchical_clustering_fit$method, "\n")
cat("Distance:", attr(hierarchical_distance_matrix, "method"), "\n")

hierarchical_clusters_raw <- cutree(hierarchical_clustering_fit, k = kmeans_final_k)
pca_country_scores_df$hc_cluster <- factor(hierarchical_clusters_raw[rownames(pca_country_scores_df)])

cat("\n── Hierarchical cluster assignment ──\n")
hierarchical_country_assignments_df <- pca_country_scores_df[order(pca_country_scores_df$hc_cluster, pca_country_scores_df$cntry),
                             c("cntry", "hc_cluster", "km_cluster")]
print(hierarchical_country_assignments_df, row.names = FALSE)

cat("\n── Italy's Hierarchical cluster ──\n")
hierarchical_italy_cluster <- pca_country_scores_df[pca_country_scores_df$cntry == "IT", "hc_cluster"]
cat("Italy is in Hierarchical cluster:", as.character(hierarchical_italy_cluster), "\n")

cluster_comparison_cross_table <- table(KMeans = pca_country_scores_df$km_cluster, Hierarchical = pca_country_scores_df$hc_cluster)
cat("\n── Cluster cross-tabulation (K-Means vs Hierarchical) ──\n")
print(cluster_comparison_cross_table)

total_country_count    <- nrow(pca_country_scores_df)
cluster_agreement_count <- sum(apply(cluster_comparison_cross_table, 1, max))
cat("Countries in agreed clusters (greedy match):", cluster_agreement_count,
    "/", total_country_count, "\n")
cat("Countries that switch methods:", total_country_count - cluster_agreement_count, "\n")

cat("\n── Countries per Hierarchical cluster ──\n")
hierarchical_countries_by_cluster <- split(pca_country_scores_df$cntry, pca_country_scores_df$hc_cluster)
for (cl in names(hierarchical_countries_by_cluster)) {
  cat("Cluster", cl, ":", paste(sort(hierarchical_countries_by_cluster[[cl]]), collapse = ", "), "\n")
}


# ── PLOT 7: Dendrogram ────────────────────────────────────────────────────────

dend_cut_height <- hierarchical_clustering_fit$height[
  length(hierarchical_clustering_fit$height) - kmeans_final_k + 1
]

p7 <- fviz_dend(
  hierarchical_clustering_fit,
  k                 = kmeans_final_k,
  k_colors          = cluster_colors_palette,
  color_labels_by_k = TRUE,
  rect              = TRUE,
  rect_fill         = FALSE,
  rect_border       = cluster_colors_palette,
  horiz             = FALSE,
  type              = "rectangle",
  main              = "",
  xlab              = "",
  ylab              = ""
) +
  geom_hline(yintercept = dend_cut_height,
             linetype = "dashed", colour = "grey40", linewidth = 0.7) +
  labs(
    title    = paste0("Hierarchical Clustering Dendrogram (Ward's D2, k=", kmeans_final_k, ")"),
    subtitle = "ESS Round 11 | 30 countries × 19 attitude variables | Euclidean distance",
    x        = NULL,
    y        = "Height (Ward's D2 criterion)",
    caption  = paste0("Dashed line = cut height for k=", kmeans_final_k, " clusters")
  ) +
  theme_report() +
  theme(
    axis.text.x        = element_text(angle = 45, hjust = 1, face = "bold", size = 10),
    panel.grid.major.x = element_blank()
  )

ggsave("figures/unsupervised-p7-dendrogram.png", p7,
       width = 12, height = 7, dpi = 200, bg = "white")
print(p7)


# ── STEP 6: Cluster Characterization ─────────────────────────────────────────

country_means_with_clusters <- country_attitude_means %>%
  left_join(
    pca_country_scores_df[, c("cntry", "km_cluster", "hc_cluster")],
    by = "cntry"
  )

cluster_raw_means_df <- country_means_with_clusters %>%
  group_by(km_cluster) %>%
  summarise(across(all_of(attitude_vars), ~ round(mean(.x, na.rm = TRUE), 3)),
            n_countries = n(),
            .groups = "drop")

cat("\n── Cluster Profiles (K-Means, mean of each attitude variable) ──\n")
print(as.data.frame(cluster_raw_means_df), row.names = FALSE)

cluster_raw_means_transposed <- as.data.frame(t(cluster_raw_means_df[, attitude_vars]))
colnames(cluster_raw_means_transposed) <- paste0("Cluster_", cluster_raw_means_df$km_cluster)
cluster_raw_means_transposed$variable  <- rownames(cluster_raw_means_transposed)
cluster_raw_means_transposed <- cluster_raw_means_transposed[, c("variable", colnames(cluster_raw_means_transposed)[1:(ncol(cluster_raw_means_transposed)-1)])]

cat("\n── Cluster Profiles - Transposed (variables as rows) ──\n")
print(cluster_raw_means_transposed, row.names = FALSE, digits = 3)

cat("\n── Country membership per K-Means cluster ──\n")
for (cl in sort(unique(country_means_with_clusters$km_cluster))) {
  members <- country_means_with_clusters$cntry[country_means_with_clusters$km_cluster == cl]
  cat("Cluster", cl, "(n=", length(members), "):",
      paste(sort(members), collapse = ", "), "\n")
}

cat("\n── Italy: Full Attitude Profile ──\n")
italy_profile <- country_means_with_clusters[country_means_with_clusters$cntry == "IT",
                                          c("cntry", attitude_vars, "km_cluster", "hc_cluster")]
print(t(italy_profile), quote = FALSE)


# ── PLOT 8: Cluster Profile Heatmap ──────────────────────────────────────────

country_standardized_scores_df <- as.data.frame(scale(country_mean_matrix))
country_standardized_scores_df$cntry      <- rownames(country_standardized_scores_df)
country_standardized_scores_df$km_cluster <- pca_country_scores_df$km_cluster[match(country_standardized_scores_df$cntry, pca_country_scores_df$cntry)]

cluster_standardized_means_df <- country_standardized_scores_df %>%
  group_by(km_cluster) %>%
  summarise(across(all_of(attitude_vars), ~ round(mean(.x, na.rm = TRUE), 3)),
            .groups = "drop")

cluster_standardized_means_long <- cluster_standardized_means_df %>%
  pivot_longer(cols = all_of(attitude_vars), names_to = "variable", values_to = "z_mean")

attitude_variable_ordering <- c("trstprl", "trstlgl", "trstplc", "trstplt", "trstprt",
               "stfgov", "stfdem", "stfeco", "stfhlth",
               "imsmetn", "imdfetn", "imbgeco", "imwbcnt",
               "happy", "ppltrst", "sclmeet",
               "lrscale", "polintr", "euftf")

cluster_standardized_means_long$variable <- factor(cluster_standardized_means_long$variable, levels = rev(attitude_variable_ordering))

p8 <- ggplot(cluster_standardized_means_long, aes(x = km_cluster, y = variable, fill = z_mean)) +
  geom_tile(colour = "white", linewidth = 0.6) +
  geom_text(aes(label = sprintf("%.2f", z_mean)),
            size = 3, colour = "grey20") +
  scale_fill_gradient2(
    low      = CLR_HI,
    mid      = "white",
    high     = CLR_LO,
    midpoint = 0,
    name     = "Z-score\n(cluster mean)"
  ) +
  labs(
    title    = "Cluster Attitude Profiles - Standardized Means",
    subtitle = "Red = below cross-country average; Blue = above average",
    x        = paste0("K-Means Cluster (k=", kmeans_final_k, ")"),
    y        = NULL,
    caption  = "ESS Round 11 | Each cell = cluster mean on standardized scale"
  ) +
  theme_report() +
  theme(
    panel.grid.major = element_blank(),
    axis.text.y      = element_text(size = 10)
  )

ggsave("figures/unsupervised-p8-profile-heatmap.png", p8,
       width = 7, height = 8, dpi = 200, bg = "white")
print(p8)


# ── PLOT 9: Full Biplot ───────────────────────────────────────────────────────

biplot_arrow_expansion_scale <- 28

biplot_country_scores_df <- pca_country_scores_df
biplot_variable_loadings_df <- data.frame(
  variable = rownames(pca_attitude_model$rotation),
  x_end    = pca_attitude_model$rotation[, 1] * biplot_arrow_expansion_scale,
  y_end    = pca_attitude_model$rotation[, 2] * biplot_arrow_expansion_scale,
  block    = attitude_block_labels[rownames(pca_attitude_model$rotation)]
)

p9 <- ggplot() +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "grey75", linewidth = 0.4) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = "grey75", linewidth = 0.4) +
  geom_segment(data = biplot_variable_loadings_df,
               aes(x = 0, y = 0, xend = x_end, yend = y_end, colour = block),
               arrow = arrow(length = unit(0.18, "cm"), type = "open"),
               linewidth = 0.7, alpha = 0.75) +
  geom_text_repel(data = biplot_variable_loadings_df,
                  aes(x = x_end, y = y_end, label = variable, colour = block),
                  size         = 2.9,
                  box.padding  = 0.25,
                  max.overlaps = 30,
                  fontface     = "italic") +
  geom_point(data = biplot_country_scores_df,
             aes(x = PC1, y = PC2, fill = km_cluster),
             shape = 21, size = 4, colour = "white", stroke = 0.5) +
  geom_text_repel(data = biplot_country_scores_df,
                  aes(x = PC1, y = PC2, label = cntry, colour = km_cluster),
                  size          = 3.4,
                  fontface      = "bold",
                  box.padding   = 0.45,
                  point.padding = 0.3,
                  segment.size  = 0.3,
                  max.overlaps  = 30) +
  scale_fill_manual(
    values = cluster_colors_palette,
    name   = paste0("K-Means\ncluster (k=", kmeans_final_k, ")")
  ) +
  scale_colour_manual(
    values = c(cluster_colors_palette,
               "A: Institutional Trust"   = "#4575b4",
               "B: Political Satisfaction" = "#91bfdb",
               "C: Immigration Attitudes" = "#d73027",
               "D: Wellbeing & Social"    = "#74add1",
               "E: Political Positioning" = "#fc8d59"),
    guide = "none"
  ) +
  labs(
    title    = "PCA Biplot - Country Clusters and Attitude Dimensions",
    subtitle = "Points = countries colored by K-Means cluster; arrows = attitude variable loadings",
    x        = pca_pc1_axis_label,
    y        = pca_pc2_axis_label,
    caption  = "ESS Round 11 | 30 countries x 19 attitude variables"
  ) +
  theme_report() +
  theme(legend.position = "right")

ggsave("figures/unsupervised-p9-biplot.png", p9,
       width = 11, height = 8.5, dpi = 200, bg = "white")
print(p9)
```
