# Data dictionary

Five files — `Ex1.csv` … `Ex5.csv` — one row per participant, UTF-8 CSV, one file
per experiment in manuscript order. Empty cells are missing responses (`NA` in R).
No row has been deleted: `code/analysis.R` applies the exclusion rules listed for
each experiment, prints the resulting *N*, and records the participant flow in the
`Sample_flow` sheet of the corresponding workbook.

---

## Columns common to all files

| Column | Description | Values |
|---|---|---|
| `Group` | Experimental condition, as printed on the questionnaire booklet | `g1` … `g6`, see each experiment |
| `Questionnaire number` | Running number of the booklet within the experiment (assigned after collection; identifies no one) | integer |
| `Age` | Age in years, as reported by the participant | 17–55 |
| `Major` | Field of study as reported, translated from Chinese into English (mapping below) | text, occasionally missing |
| `Qx_Response` | Answer to question *x* of the booklet | see each experiment |

`Q1_Response` … `Q5_Response` are **not** the same item across experiments: the
question numbering restarts in every booklet. Each experiment below lists the
meaning of its own items. The full Chinese wording is in
[`materials/stimuli_and_questionnaires_zh.docx`](../materials/stimuli_and_questionnaires_zh.docx).

### Translation of `Major`

| Chinese as recorded | English in the files |
|---|---|
| 哲学 / 哲  学 | Philosophy |
| 理学 / 理  学 | Science |
| 法学 / 法  学 | Law |
| 工学 | Engineering |
| 教育学 | Education |
| 历史学 | History |
| 艺术学 | Arts |
| 文学 / 文  学 | Literature |
| 经济学 | Economics |
| 社会工作 / 社会工作专业 | Social Work |
| 医学 / 医  学 | Medicine |
| 马理论 / 马克思主义理论 | Marxist Theory |
| 思想政治教育 / 思政 | Ideological and Political Education |
| 管理学 | Management |
| 财务管理 | Financial Management |
| 统计学 | Statistics |
| 社会科学 | Social Sciences |
| 社会学 | Sociology |
| 心理学 | Psychology |
| 教育技术学 | Educational Technology |
| 人工智能 | Artificial Intelligence |
| 体育 | Physical Education |
| 高中 | High school |
| 其他 | Other |

The original Chinese strings differed only in stray spaces (e.g. `理  学` vs
`理学`); spaces were removed and the labels translated. No other change was made
to the data.

---

## `Ex1.csv` — Experiment 1: cultural priming × conversational relevance

3 × 2 between-subjects design. Each booklet opens with two Cognitive Reflection
Test items, then the prime check, then the critical item.

| `Group` | Prime | Relevance | *n* raw | *n* analysed |
|---|---|---|---|---|
| `g1` | collectivism | high | 33 | 33 |
| `g2` | collectivism | low | 33 | 33 |
| `g3` | individualism | high | 32 | 32 |
| `g4` | individualism | low | 31 | 31 |
| `g5` | control (no prime) | high | 31 | 30 |
| `g6` | control (no prime) | low | 31 | 31 |

| Column | Item | Values |
|---|---|---|
| `Q1_Response` | CRT item 1 (machines producing parts) | 1–4 = options A–D |
| `Q2_Response` | CRT item 2 (probability of A and B) | 1–4 = options A–D |
| `Q3_Response` | Prime check: "which cultural cognitive mode does this text express?" — **not asked in `g5`/`g6`** | 1 or 2 (option A / option B) |
| `Q4_Response` | Multi-select item about the primed value (which statements describe it); in `g5`/`g6` a parallel neutral item about coffee | letters of the chosen options, e.g. `AC`, `BCD` |
| `Q5_Response` | Critical item: (A) Li Ming is a hobby paraglider, (B) Li Ming is a hobby paraglider **and** has the described further trait | 1 = A, 2 = B |

**Reading `Q3_Response`.** The two booklets print the two options in opposite
order (collectivism booklet: A = individualism, B = collectivism; individualism
booklet: A = collectivism, B = individualism), so in every booklet the *primed*
mode is option **B**. `Q3_Response == 2` therefore means "correctly recognised
the prime" for all four primed groups, which is how `code/analysis.R` reports it
(sheet `Q3_recognition`). The observed recognition rates are 1.00, 0.91, 0.91 and
0.87 for `g1`–`g4`.

`CE = 1` ⇔ option **B** (the conjunction).
Exclusion rules: complete demographics (`Group`, `Questionnaire number`, `Age`,
`Major`); `Q1_Response` and `Q2_Response` in 1–4; `Q3_Response` in {1, 2} for
`g1`–`g4`; `Q4_Response` without repeated letters; `Q5_Response` in {1, 2}.
Analysed *N* = 190.

### Data-cleaning notes

* **The 191st participant.** The manuscript reports 191 participants (96 online +
  95 paper) for this experiment; the screening rule above analyses 190, because
  `g5`, questionnaire 12 (age 17) has no `Major`. `Major` is only used as a
  completeness check and enters no model. If the 191-participant analysis is
  wanted, delete `!is.na(Major)` from `clean_experiment()` in
  `code/analysis.R`; that participant answered `Q5_Response = 2` (a conjunction
  error).
* Ages reported as 17 (the participant above) and 18–22 otherwise are transcribed
  as recorded.

---

## `Ex2.csv` — Experiment 2: context × question space

2 × 2 between-subjects design: context (present / absent) × question space
(consistent / inconsistent with the context).

| `Group` | Context | Question space | *n* |
|---|---|---|---|
| `g1` | absent | consistent | 25 |
| `g2` | present | consistent | 32 |
| `g3` | absent | inconsistent | 31 |
| `g4` | present | inconsistent | 33 |

| Column | Item | Values |
|---|---|---|
| `Q1_Response` | Informativity check: "which statement is more effective for answering whether Dan owns an umbrella?" | 1–7; 1 = A clearly more effective, 4 = equally effective, 7 = B clearly more effective |
| `Q2_Response_RA` | Rank of option A ("Dan is a mountain-climbing expert") in the ranking task | 1–3, 1 = most likely |
| `Q2_Response_RB` | Rank of option B ("… and teaches music") | 1–3 |
| `Q2_Response_RC` | Rank of option C ("… and owns an umbrella", the conjunction) | 1–3 |

`CE = 1` ⇔ `Q2_Response_RC < Q2_Response_RA`, i.e. the conjunctive option C was
ranked **above** the single conjunct A (smaller rank = judged more likely).
Exclusion rules: complete demographics; `Q1_Response` in 1–7; the three ranks all
in 1–3 and a permutation of 1, 2, 3. Analysed *N* = 121.

Note: one participant reported age 55; the value is transcribed as recorded and
age enters no model.

---

## `Ex3.csv` — Experiment 3: mathematical informativity (low / medium / high)

Three between-subjects levels of mathematical informativity (probability
information about 100 job applicants: vague / verbal quantifiers / exact numbers).

| `Group` | Condition | *n* raw | *n* analysed |
|---|---|---|---|
| `g1` | Low (vague: "some … others") | 33 | 33 |
| `g2` | Medium (verbal: "most … a few") | 32 | 32 |
| `g3` | High (exact: 65 vs 35 of 100) | 31 | 27 |

| Column | Item | Values |
|---|---|---|
| `Q1_Response` | "Is the probability information in the text clear?" | 1–7 (1 = very unclear … 7 = very clear) |
| `Q2_Response` | Which is more likely: (a) the applicant is a good team worker, or (b) the applicant is a good team worker **and** an independent innovator? | 1 = a, 2 = b |

`CE = 1` ⇔ option **b** (the conjunction).
Exclusion rules: complete demographics; `Q1_Response` in 1–7; `Q2_Response` in
1 or 2. Four participants in `g3` left age and/or major blank and are therefore
excluded, which gives the 33/32/27 = 92 reported in the manuscript.

---

## `Ex4.csv` — Experiment 4: dice paradigm

Two between-subjects conditions (probability space made clear vs left unclear).

| `Group` | Condition | *n* |
|---|---|---|
| `g1` | Unclear probability space | 33 |
| `g2` | Clear probability space (booklet states p(odd) = 1/2, p(odd and > 5) = 1/3) | 32 |

| Column | Item | Values |
|---|---|---|
| `Q1_Response` | Critical item, **`g1` only**: which is more likely, (A) the sum is odd, or (B) the sum is odd and greater than 5? | 1 = A, 2 = B |
| `Q2_Response` | Same critical item, **`g2` only** | 1 = A, 2 = B |

`CE = 1` ⇔ the participant chose option **B** (the conjunction).
Exclusion rules: complete demographics; the group-specific response must be 1 or 2.
Analysed *N* = 65 (33 + 32).

---

## `Ex5.csv` — Experiment 5: mathematical informativity × representativeness

2 × 2 between-subjects design (clarity high / low × representativeness high / low).

| `Group` | Clarity | Representativeness | *n* |
|---|---|---|---|
| `g1` | high | high | 31 |
| `g2` | high | low | 25 |
| `g3` | low | high | 30 |
| `g4` | low | low | 31 |

| Column | Item | Values |
|---|---|---|
| `Q1_Response` | Critical item: (A) she majors in computer science, (B) she majors in CS **and** joins the programming club, (C) the two are equally likely | 1 = A, 2 = B, 3 = C |
| `Q2_Response` | Clarity check ("is the information about the student's major and club clear?") | 1–7 |
| `Q3_Response` | Representativeness check ("does the club match the description?") | 1–7 |

`CE = 1` ⇔ the participant chose **B or C**; only option A counts as a correct
answer. Exclusion rules: complete demographics; `Q1_Response` in 1–3;
`Q2_Response` and `Q3_Response` in 1–7. Analysed *N* = 117.
