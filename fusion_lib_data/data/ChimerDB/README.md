# ChimerDB

Source: ChimerDB (KOBIC), https://www.kobic.re.kr/chimerdb/

- `ChimerKB.fusions`, `ChimerPub.fusions`, `ChimerSeq.fusions`: ChimerDB 3.0 lists
  (unchanged; kept for gene names and orientations not in 4.1).
- `ChimerKB4.tsv.gz`: ChimerDB 4.1 ChimerKB table, tab-delimited export of
  `ChimerKB4.xlsx` (https://www.kobic.re.kr/chimerdb/downloads?name=ChimerKB4.xlsx),
  downloaded Dec 14, 2026.
- `ChimerKB4.1.fusions`: generated from it with
  `util/chimerkb4_to_fusions.py ChimerKB4.tsv hgnc_complete_set.txt.gz`.

Both ChimerKB files load under the `ChimerKB` tag (a free-pass annotation in
AnnotFilterRule.pm). ChimerKB includes entries ChimerDB curated from COSMIC;
this library does not load any COSMIC data directly.
