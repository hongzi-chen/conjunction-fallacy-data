# Data and analysis code for *The conjunction fallacy: relevance or informativity?*

This repository contains the de-identified raw data, the experimental materials,
and the complete analysis code for the five experiments reported in the manuscript
*The conjunction fallacy: relevance or informativity?* (JEP: General).

All participants were native Chinese-speaking university students recruited in
China; they were compensated 2 CNY each. Materials were presented in Chinese.

---

## Contents

```
.
├── data/                  Ex1.csv … Ex5.csv, one row per participant
├── code/
│   └── analysis.R         every model and every table reported in the manuscript
├── materials/
│   └── stimuli_and_questionnaires_zh.docx
├── docs/
│   └── data_dictionary.md coding of every variable and every group
├── README.md
├── CITATION.cff
├── LICENSE                MIT (code)
└── LICENSE-data.txt       CC BY 4.0 (data and materials)
```

`Ex1.csv` … `Ex5.csv` correspond to Experiments 1–5 of the manuscript, in order.

| File | Experiment | Design | Raw rows | Analysed *N* |
|---|---|---|---|---|
| `Ex1.csv` | 1 | 3 × 2 cultural prime × conversational relevance | 191 | 190 |
| `Ex2.csv` | 2 | 2 × 2 context × question space | 121 | 121 |
| `Ex3.csv` | 3 | mathematical informativity: low / medium / high | 96 | 92 |
| `Ex4.csv` | 4 | dice paradigm, clear vs unclear probability space | 65 | 65 |
| `Ex5.csv` | 5 | 2 × 2 mathematical informativity × representativeness | 117 | 117 |

* `Ex3` contains four rows with missing age and/or major; the manuscript reports
  the 92 participants who provided complete demographic information (33/32/27).
* `Ex1` contains one participant with a missing major. The screening rule in
  `code/analysis.R` excludes that row, which leaves 190 analysed participants;
  `Paper_Results/Experiment1_Results.xlsx` (sheet `Sample_flow`) documents the
  flow from 191 to 190. See `docs/data_dictionary.md` (section *Data-cleaning
  notes*) if the 191-participant version is wanted.

---

## Data format

UTF-8 CSV with a header row, one row per participant. Missing responses are empty
cells and are read as `NA` by the code. All collected rows are present: the
exclusion rules that produce the analysed sample are applied by
`code/analysis.R`, which prints the resulting *N* and records it in the
`Sample_flow` sheet of every workbook.

### Conjunction-error coding

| Experiment | Conjunction error (`CE = 1`) when … |
|---|---|
| 1 | the participant chose option B (the conjunction) instead of option A |
| 2 | the conjunctive option C was ranked **above** the single conjunct A |
| 3 | the participant chose option b (the conjunction) instead of option a |
| 4 | the participant chose option B (the conjunction) instead of option A |
| 5 | the participant chose option B or option C (both conjunctions) instead of option A |

Full item wording, the option letters, and the meaning of every `Group` code are
in [`docs/data_dictionary.md`](docs/data_dictionary.md) and in
[`materials/stimuli_and_questionnaires_zh.docx`](materials/stimuli_and_questionnaires_zh.docx).

---

## Reproducing the analyses

### 1. Install R

R >= 4.0 (the code was tested with R 4.5.3). RStudio is not required but makes
the script easier to read and run.

* R: <https://cloud.r-project.org/>
* RStudio Desktop (optional): <https://posit.co/download/rstudio-desktop/>

On Windows, download `R-x.y.z-win.exe`, run it, and accept the defaults (the
installer needs administrator rights). Avoid Chinese characters in the folder
path where you unzip this repository.

### 2. Get the files

Download the repository (**Code -> Download ZIP**) and unzip it, or clone it:

```bash
git clone https://github.com/hongzi-chen/conjunction-fallacy-data.git
```

### 3. Run the script

The script needs four packages — `dplyr`, `tidyr`, `readr`, `openxlsx` — plus
`MASS`, which ships with R. Install them once with

```r
install.packages(c("dplyr", "tidyr", "readr", "openxlsx"))
```

**In RStudio** — open `code/analysis.R` and click **Source** (or press
`Ctrl+Shift+Enter`). The script locates `data/` and writes to `Paper_Results/`
relative to its own location, so the working directory does not matter.

**From a terminal** — from the repository root:

```bash
Rscript code/analysis.R
```

On Windows, if `Rscript` is not on your `PATH`, use the full path, e.g.

```
"C:\Program Files\R\R-4.5.3\bin\Rscript.exe" code/analysis.R
```

The whole analysis takes a few seconds. Results are printed to the console and
written to `Paper_Results/`:

| Workbook | Experiment | Manuscript tables |
|---|---|---|
| `Paper_Results/Experiment1_Results.xlsx` | 1 | Tables 1–4 |
| `Paper_Results/Experiment2_Results.xlsx` | 2 | Tables 5–9 |
| `Paper_Results/Experiment3_Results.xlsx` | 3 | Tables 10–13 |
| `Paper_Results/Experiment4_Results.xlsx` | 4 | Tables 14–16 |
| `Paper_Results/Experiment5_Results.xlsx` | 5 | Tables 17–23 |

Every workbook contains a **`Table_index`** sheet listing, for each manuscript
table number, the sheet that holds it, the outcome, the coding, the reference
category and the *N* used. A `Model_tests` sheet collects all likelihood-ratio
tests, `Model_coefficients` all coefficients with ORs and 95% CIs, and
`Sample_flow` the number of participants retained per group. Coefficients, odds
ratios, 95% CIs, likelihood-ratio chi-square and *p* values reproduce the values
in the manuscript up to rounding.

### Input checking

`code/analysis.R` validates the data before analysing it: it stops with an
explicit message if a column is missing, a group is absent, a questionnaire
number is duplicated, or a response falls outside its allowed range. A silent
wrong answer is therefore not possible — if the script stops, the CSV does not
match the expected layout.

### If something goes wrong

* **`file.choose()` dialog appears** — the script could not find `data/`. Keep the
  folder structure (`code/` next to `data/`) or re-run from the repository root.
* **A package is missing** — run `install.packages("dplyr")` etc. and re-source.
* **Characters look garbled in Excel** — the CSVs are UTF-8. Import them with
  *Data -> From Text/CSV -> 65001: Unicode (UTF-8)* rather than double-clicking.

---

## Materials

`materials/stimuli_and_questionnaires_zh.docx` contains the full Chinese wording
of every item, for every group, in all five experiments (background stories,
options, rating scales), together with the group numbering. The items are
identical to those administered; the file is the coding key for the `Group`
column.

---

## Privacy and ethics

* All data were anonymised before deposit. The files contain **no** names,
  student IDs, phone numbers, WeChat IDs, questionnaire-platform IDs or IP
  addresses. The only demographic variables are exact age and field of study.
* `Questionnaire number` is a within-experiment running number assigned after
  collection; it identifies no one.
* Participants gave informed consent and were compensated 2 CNY each. The study
  was approved by [INSTITUTION / ETHICS COMMITTEE — to be completed].
* Participants were told that their responses would be used for research on
  judgement and decision making and that anonymised data might be shared.

---

## License

* Code: MIT — see [`LICENSE`](LICENSE).
* Data and materials: Creative Commons Attribution 4.0 International (CC BY 4.0)
  — see [`LICENSE-data.txt`](LICENSE-data.txt).

---

## Citation

If you use these data or this code, please cite the manuscript and this
repository:

```bibtex
@misc{chen2026conjunction,
  author       = {Chen, Hongzi and Wu, Yujun},
  title        = {Data and analysis code for: The conjunction fallacy: relevance or informativity?},
  year         = {2026},
  publisher    = {GitHub},
  howpublished = {\url{https://github.com/hongzi-chen/conjunction-fallacy-data}},
  note         = {Version 1.1.0}
}
```

<!-- When the Zenodo DOI exists, uncomment:
[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.XXXXXXX.svg)](https://doi.org/10.5281/zenodo.XXXXXXX)
-->

---

## Contact

Hongzi Chen — <2825998496@qq.com>
