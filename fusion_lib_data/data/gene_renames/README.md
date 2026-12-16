# Gene symbol renames

`gene_symbol_renames.tsv` (old_symbol, current_symbol, evidence) lets
build_fusion_lib.pl give every gene-pair annotation under both older and
current gene symbols, so one fusion lib serves genome libs built on any
GENCODE release (v19 through v49).

Generated with `util/build_gene_rename_table.py` from:
- HGNC `hgnc_complete_set.txt` (downloaded Dec 14, 2026): prev_symbol -> symbol.
  Alias symbols are not used.
- GENCODE v19 and v37 annotation gtfs, and the CTAT v22, v44 and v49
  `ref_annot.gtf.gene_spans`: the same Ensembl gene id named differently in
  an older and a newer release.

Renames are dropped when the old symbol is still a current symbol, is used
for more than one gene in some release, or resolves to more than one
current symbol.

At build time an alias key receives every tag it lacks from its source keys,
except HGNC_GENEFAM; COMPLEX `RENAMED_FROM` names the source keys.
