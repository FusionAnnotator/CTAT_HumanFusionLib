# DepMap fusion calls

`OmicsFusionFiltered.26Q3.csv.gz`: the DepMap Public 26Q3 `OmicsFusionFiltered.csv`
(downloaded Dec 15 2026 from depmap.org, gzipped unchanged).

`Model.csv.gz`: DepMap model annotations (Model.csv, Nov 16 2026), used to
name cell lines (CCLEName, or StrippedCellLineName_LINEAGE when empty).

Columns used by `loaders/DepMap.pm`: `ModelID`, `IsDefaultEntryForModel`,
`FFPM`, `Gene1` and `Gene2` (5' and 3' partners, as "SYMBOL (ENSG...)").
Only default entries per model with FFPM >= 0.1 are loaded.
`CanonicalFusionName` is not used for the key because it is ordered
alphabetically rather than 5'--3'.

## Citation

DepMap, Broad (2026). DepMap Public 26Q3. Dataset. depmap.org
