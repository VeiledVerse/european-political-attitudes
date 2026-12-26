# Two Ways to Read a Continent: Who Wants Fewer Immigrants, and Which Countries Think Alike

I read the answers of 50,116 people in 30 European countries twice: once to predict who wants fewer immigrants, once to see which countries think alike. Knowing someone's country helps the prediction more than any other answer they give. Countries differ most in how much they trust their institutions, but that explains only about a seventh of the gap on immigration. Then I sent a model trained on 36,000 interviews to countries it had never seen. In 9 of 30, 100 interviews with locals did just as well.

![Share of people who want fewer immigrants, from 15% in Sweden to 90% in Hungary](figures/supervised-p1-country-rates.png)

There are two reports, on [the people](reports/1-supervised-learning.pdf) and on [the countries](reports/2-unsupervised-learning.pdf), and the [slides](reports/statistical-learning-presentation.pdf). I made the first version for Silvia Salini's statistical learning course at the University of Milan.

## Run it

With R 4.6.2:

```
Rscript -e "renv::restore()"
Rscript code/supervised.R      # who wants fewer immigrants
Rscript code/transfer.R        # the same model, in a country it has never seen
Rscript code/unsupervised.R    # which countries think alike
```
