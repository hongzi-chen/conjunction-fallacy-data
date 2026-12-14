# Data and analysis code for *The conjunction fallacy: relevance or informativity?*

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25177454.svg)](https://doi.org/10.5281/zenodo.25177454)

Raw data, experimental materials and analysis code for the five experiments in
the manuscript *The conjunction fallacy: relevance or informativity?*

Participants were native Chinese-speaking university students recruited in China
and paid 2 CNY each. The materials were administered in Chinese.

## What is here

```
.
├── data/                  Ex1.csv … Ex5.csv, one row per participant
├── code/analysis.R        every model and every table in the manuscript
├── materials/             stimuli and questionnaires (Chinese)
├── docs/data_dictionary.md
├── README.md
├── CITATION.cff
├── LICENSE                MIT (code)
└── LICENSE-data.txt       CC BY 4.0 (data and materials)
```

`Ex1.csv` … `Ex5.csv` are the five experiments, in the order they appear in the
manuscript.

| File | Experiment | Design | Raw rows | Analysed *N* |
| --- | --- | --- | --- | --- |
| `Ex1.csv` | 1   | 3 × 2 cultural prime × conversational relevance | 191 | 190 |
| `Ex2.csv` | 2   | 2 × 2 context × question space | 121 | 121 |
| `Ex3.csv` | 3   | mathematical informativity: low / medium / high | 96  | 92  |
| `Ex4.csv` | 4   | dice paradigm, clear vs unclear probability space | 65  | 65  |
| `Ex5.csv` | 5   | 2 × 2 mathematical informativity × representativeness | 117 | 117 |

Two notes on the sample sizes. In Experiment 3, four rows have a missing age or
major; the 92 participants reported in the manuscript are those with complete
demographic information (33/32/27). In Experiment 1, one participant left the
major blank; the screening rule in `code/analysis.R` drops that row, so the
analysis runs on 190 rather than 191. The `Sample_flow` sheet of each workbook
gives the exact count per group, and `docs/data_dictionary.md` explains how to
recover the 191-participant version.

The CSVs are UTF-8, one row per participant, empty cells for missing responses.
All collected rows are present: the exclusions are applied by the script, not
baked into the files.

### What counts as a conjunction error

| Experiment | `CE = 1` when … |
| --- | --- |
| 1   | the participant chose option B (the conjunction) instead of option A |
| 2   | the conjunctive option C was ranked **above** the single conjunct A |
| 3   | the participant chose option b (the conjunction) instead of option a |
| 4   | the participant chose option B (the conjunction) instead of option A |
| 5   | the participant chose option B or option C (both conjunctions) instead of option A |

Item wording, option letters and the meaning of every `Group` code are in
[`docs/data_dictionary.md`](docs/data_dictionary.md); the full Chinese
questionnaire is in
[`materials/stimuli_and_questionnaires_zh.docx`](materials/stimuli_and_questionnaires_zh.docx).

## Running the code

R >= 4.0 is required (tested on 4.5.3), with four packages:

```r
install.packages(c("dplyr", "tidyr", "readr", "openxlsx"))
```

`MASS`, used for the ordinal models, ships with R.

Then, from the repository root:

```bash
Rscript code/analysis.R
```

or open `code/analysis.R` in RStudio and click **Source**. The script finds
`data/` relative to its own location and writes to `Paper_Results/`, so the
working directory does not matter. On Windows, keep the repository in a path
without Chinese characters.

Before fitting anything, the script checks the input: a missing column, a missing
group, a duplicated questionnaire number or an out-of-range response stops it
with an error naming the experiment and the row.

The whole analysis takes a few seconds and writes five workbooks:

| Workbook | Experiment | Manuscript tables |
| --- | --- | --- |
| `Paper_Results/Experiment1_Results.xlsx` | 1   | Tables 1–4 |
| `Paper_Results/Experiment2_Results.xlsx` | 2   | Tables 5–9 |
| `Paper_Results/Experiment3_Results.xlsx` | 3   | Tables 10–13 |
| `Paper_Results/Experiment4_Results.xlsx` | 4   | Tables 14–16 |
| `Paper_Results/Experiment5_Results.xlsx` | 5   | Tables 17–23 |

In each workbook, `Table_index` says which manuscript table every sheet belongs
to. `Model_tests` collects the likelihood-ratio tests, `Model_coefficients` the
coefficients with odds ratios and 95% CIs, and `Sample_flow` the number of
participants retained per group. The values reproduce the manuscript's tables up
to rounding.

### If it doesn't work

- A **file chooser** opens: the script cannot find `data/`. Keep `code/` next to
  `data/`, or run it from the repository root.
- A **package is missing**: run `install.packages("dplyr")` and source again.
- **Garbled characters in Excel**: the CSVs are UTF-8. Import via
  *Data → From Text/CSV → 65001: Unicode (UTF-8)* rather than double-clicking.

## Materials

`materials/stimuli_and_questionnaires_zh.docx` gives the full Chinese wording of
every item, for every group, in all five experiments — background stories,
options, rating scales — together with the group numbering used in the `Group`
column.

## Ethics and privacy

The study was approved by the Research Ethics Committee of South China Normal
University. Participants read an information statement before taking part, joined
voluntarily, and were paid 2 CNY each.

Data were collected anonymously. The questionnaires asked for no names, student
IDs or contact details, and the files here contain none, nor any phone numbers,
WeChat IDs, questionnaire-platform IDs or IP addresses. The only demographic
variables are age and field of study; `Questionnaire number` is a running number
assigned after collection. Responses are used for academic research only.

## License

- Code: MIT — see [`LICENSE`](LICENSE).
- Data and materials: Creative Commons Attribution 4.0 International (CC BY 4.0)
  — see [`LICENSE-data.txt`](LICENSE-data.txt).

## Citation

If you use these data or this code, please cite the manuscript and this
repository:

```bibtex
@misc{fei2026conjunction,
  author       = {Fei, Dingzhou and Chen, Hongzi and Chen, Xiang and Ma, Guanhui and Wu, Yujun and Liang, Xianhua},
  title        = {Data and analysis code for: The conjunction fallacy: relevance or informativity?},
  year         = {2026},
  publisher    = {GitHub},
  howpublished = {\url{https://github.com/hongzi-chen/conjunction-fallacy-data}},
  note         = {Version 1.1.0}
}
```

The archived version of record is Zenodo record
[10.5281/zenodo.25177454](https://doi.org/10.5281/zenodo.25177454)
(Version 1.0, 2026-12-14). The concept DOI
[10.5281/zenodo.25177453](https://doi.org/10.5281/zenodo.25177453) always
resolves to the latest version.

## Contact

Maintained by Hongzi Chen — <2825998496@qq.com>. Correspondence about the paper:
Xianhua Liang, School of Philosophy and Social Development, South China Normal
University.
