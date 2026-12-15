# DepMap fusion calls

`OmicsFusionFiltered.26Q3.csv.gz`: the DepMap Public 26Q3 `OmicsFusionFiltered.csv`
(downloaded Dec 15 2026 from depmap.org, gzipped unchanged).

Columns used by `loaders/DepMap.pm`: `ModelID`, `IsDefaultEntryForModel`,
`Gene1` and `Gene2` (5' and 3' partners, as "SYMBOL (ENSG...)").
`CanonicalFusionName` is not used for the key because it is ordered
alphabetically rather than 5'--3'.

## Citation

DepMap, Broad (2026). DepMap Public 26Q3. Dataset. depmap.org
