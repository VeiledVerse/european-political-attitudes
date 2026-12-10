# European political attitudes

What predicts restrictive views on immigration in Europe, and how do 30 countries group by their political attitudes? Two statistical-learning studies on the European Social Survey, Round 11 (2023/24, 50,116 respondents).

## Findings

- **Supervised:** the country someone lives in is the strongest single predictor of restrictionism, followed by EU attachment, left-right position and education. Gradient boosting does best: AUC 0.805, confirmed by 10-fold cross-validation (mean 0.802, 95% CI 0.781–0.823).
- **Unsupervised:** one PCA axis explains 56.5% of the variance and separates high-trust Western democracies from lower-trust Eastern and Balkan countries. K-means and Ward clustering (k = 4) agree on 26 of 30 countries.

## What's here

| Path | Contents |
|---|---|
| `code/supervised.R` | Logistic regression, LDA, random forest, gradient boosting |
| `code/unsupervised.R` | PCA, k-means, hierarchical clustering |
| `data/` | The ESS Round 11 integrated file (edition 4.1) and its codebook |
| `figures/` | Every plot, made by the code |
| `reports/` | Both reports (R Markdown source and PDF, each PDF also without its appendix) and the presentation (PowerPoint and PDF) |

## Run it

R 4.6.2. From the project folder:

```
Rscript -e "renv::restore()"
Rscript code/supervised.R      # about 16 minutes
Rscript code/unsupervised.R
```

`renv::restore()` installs the exact package versions in `renv.lock`. Both scripts overwrite `figures/`.

## Data

European Social Survey European Research Infrastructure (ESS ERIC), ESS11 integrated file, edition 4.1, from the [ESS data portal](https://ess.sikt.no). Licensed [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/): free for non-commercial use with credit, and shared under the same license.
