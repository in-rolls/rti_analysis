# Measuring the Right to Know

An audit of online Right to Information requests in five Indian states.

Priyadarshi Amar and Gaurav Sood

[Read the paper](ms/main.pdf) · [Read the tables and figures](ms/exhibits.pdf) · [Design and definitions](docs/design.md) · [Data and provenance](docs/data.md)

This is the analysis and paper repository. [in-rolls/rti](https://github.com/in-rolls/rti) owns the office frames, sampling, issued assignments, instruments, and fieldwork viewer. The two projects exchange versioned files with checksums; neither imports the other's R code.

## TL;DR

**Does RTI work for a citizen who files online?** Not reliably, so far. As of 19 December 2026, 990 of 1,665 drawn applications are filed and 990 have passed the 30-day limit in s.7(1). Outside Telangana, 27.1% of those got any response in time and 13.2% got information.

| State | Past day 30 | Any response (%) | Reply (%) | Information supplied (%) |
| --- | ---: | ---: | ---: | ---: |
| Tamil Nadu | 525 | 13.5 | 11.8 | 6.3 |
| Tamil Nadu, adjusted for office level |  | 8.8 | 7.6 | 4.2 |
| Telangana | 211 | 0.9 | 0.9 | 0.9 |
| Karnataka | 149 | 52.3 | 50.3 | 26.2 |
| Delhi | 44 | 68.2 | 65.9 | 34.1 |
| Maharashtra | 61 | 52.5 | 45.9 | 26.2 |
| All states | 990 | 21.5 | 19.8 | 10.6 |
| All excl. Telangana | 779 | 27.1 | 24.9 | 13.2 |

Any response is any office action, including a transfer or fee demand. Reply excludes transfers. Information supplied is a reply coded full or partial by any office, including one the application was transferred to.

- **Response varies widely by state**, from 13.5% in Tamil Nadu (8.8% after weighting the results to match the proportions of headquarters and subordinate offices on the portal; this does not account for which departments were filed first) to 68.2% in Delhi and 52.3% in Karnataka. States differ in portals and in the kinds of offices sampled, so these gaps are not causal.
- **Telangana's 0.9% is silence, not missing records.** Its portal sends no status emails, so the assistants saved each application's status page. Of the 212 Telangana applications with a page, 199 show only the portal's automatic "deemed refusal", stamped 31 days after filing with no action by the office. 7 show the application fee was never paid, so the portal never sent them to an officer; they are not counted as filed.
- **Few replies answer everything.** Of 237 coded replies, 135 supply some information and 42 answer both the register request and the Section 25 return. Two coders agree on whether information was supplied in 96% of replies, but only 87% on the full disposition.
- **The legal letter shows no detectable effect yet.** The effect on any response by day 30 is 0.1 points (SE 2.8) in Tamil Nadu and 1.9 (SE 3.7) in other states, or 4.6 (SE 6.8) in Karnataka, Delhi and Maharashtra. The smallest effects we could detect are about 8.0, 10.4 and 18.9 points, so a null says little yet. This is an interim, unregistered look while filing continues.

## Reproduce

Use R 4.6.0, GNU Make, and a TeX installation with XeLaTeX and `latexmk`. R packages are pinned in `renv.lock`.

**From the derived data in this repository:**

```sh
make restore
make check
```

`make check` reruns the analysis, builds the paper and exhibit appendix, regenerates this README, lints the code, runs the tests and runs the privacy check.

`make ci-docker` runs the same checks in the standard `rocker/verse:4.6.0` image. It requires a running Docker daemon and network access for dependency restoration.

The analysis and input preparation use R throughout. There is no Python dependency. Naming, layout, and formatting conventions are documented in [docs/naming.md](docs/naming.md).

**From the original inputs:** the originals hold personal data, so they stay in the shared Drive folder rather than in git. You also need `poppler` and `tesseract`.

The originals are complete. On 2 December 2026 `make verify-raw` found every one of the 1,473 files pinned for the 29 October freeze, with matching checksums, so none of the 131 receipt or response paths an earlier listing could not locate is missing. The 2 December freeze pins 2,148 files, including the assistants' portal status pages, and verifies the same way. It was re-pinned on 3 December, to account for differences in how Drive clients name 112 reply documents. Their locations and contents were unchanged. `make verify-raw` must pass before `make rebuild`. See the [audit record](docs/paper_audit.md).

```sh
export RTI_RAW="/path/to/shared/drive/rti"
make verify-raw
make rebuild
make check
```

`make verify-raw` checks every original against `data/raw_manifest.csv`. `make rebuild` then parses the emails and RA sheets, matches messages to applications, and builds status. Unchanged code and originals should reproduce the saved data and result tables. Compiled PDFs may differ in timestamps and other binary metadata.

## Repository

| Path | Contents |
| --- | --- |
| `data/upstream.csv` | Frames and issued assignments pinned to a commit in `in-rolls/rti`; downloaded on first run |
| `data/raw_manifest.csv` | Size and checksum of each of the original files kept in Drive |
| `data/hand/` | Everything made by judgment: reply coding, second coding, adjudication, hand corrections, phone calls |
| `data/derived/` | Status records, analysis data, and coding crosswalks generated by R |
| `R/` | Shared functions for parsing, coding, estimation, tables, and figures |
| `scripts/` | Ordered analysis stages and commands for rebuilding the private inputs |
| `tabs/`, `figs/` | Generated tables, numerical macros, and figures |
| `ms/` | Editable manuscript, bibliography, and compiled PDFs |
| `docs/` | Design, definitions, provenance, and what is still missing |
| `tests/` | Parsers, sample accounting, estimators, outputs and privacy |
| `hooks/` | Pre-push guard; install with `make hooks` |

The README is generated from `docs/README.md.in`. Edit the template, not this file.

## Reading the code

Start with `scripts/99_run_all.R`: it prepares the application data, then runs the numbered analysis stages in order. `scripts/00_config.R` defines the data date, samples, and simulation settings. `scripts/01_prepare_data.R` codes departments and outcomes. `scripts/10_summarize_items.R` joins the item summary to applications. The analysis and review packet share the item rules in `R/items.R`. Other shared functions handle estimation in `R/analysis.R`, input reading and verification in `R/sources.R`, and exhibit formatting in `R/paper.R`.

`scripts/rebuild_raw.R` is a separate entry point for private-source reconstruction. Its parsing and matching helpers live in `R/raw.R`. That reconstruction remains here until the complete originals can be verified; the fieldwork intake database does not replace the frozen study record. Changes to an estimator or coding rule should update its shared function and behavioral tests, rather than repeat the calculation in another table or in manuscript prose.

## Paper development

Edit `ms/main.tex`. `make paper` runs the analysis and builds `ms/main.pdf` and `ms/exhibits.pdf`; `make manuscript` rebuilds the PDFs from existing exhibits. R writes numerical values to `tabs/macros.tex`, which the manuscript reads directly. See [the audit and design reconciliation](docs/paper_audit.md) for interpretation limits and unresolved evidence gaps.
