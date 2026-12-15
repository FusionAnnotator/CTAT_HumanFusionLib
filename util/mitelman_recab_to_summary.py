#!/usr/bin/env python3
"""
Summarize gene fusions in the Mitelman Database 'recurrent chromosome
aberrations' table (RECAB) for the CTAT fusion lib Mitelman loader.

Input: a directory holding RECAB.TXT.DATA and KODER.TXT.DATA, unpacked from
    https://storage.googleapis.com/mitelman-data-files/prod/mitelman_db.zip

Optional second argument: a csv of chromosome X/Y rows from an older release.
Starting with the Oct 2025 release, RecurrentData has no X or Y rows (so no
SS18--SSX*, TFE3 or CRLF2 fusions). Until that is fixed upstream, supply them
from the last complete release (Jul 2025), exported from BigQuery:
    SELECT * FROM `isb-cgc-bq.mitelman_versioned.RecurrentData_2025_07`
    WHERE Chromosome IN ("X","Y")
They are used only if the main table itself has no X/Y rows.

Output (stdout), one line per fusion pair, no header:
    GeneA--GeneB <tab> TumorType=cases,TumorType=cases,...

RECAB repeats each aberration once per chromosome band involved, so cases
are counted once per distinct (aberration, morphology, topography) and
summed per tumor type. Tumor types are the morphology short names, with the
topography short name appended (Morph:Topo) where RECAB gives one; spaces
become underscores. Multi-gene entries (A::B::C) give adjacent pairs.
"""

import sys, os, re, collections


def read_table(path):
    with open(path, encoding="latin-1") as fh:
        header = fh.readline().rstrip("\n").split("\t")
        for line in fh:
            vals = [v.strip() for v in line.rstrip("\n").split("\t")]
            vals += [""] * (len(header) - len(vals))
            yield dict(zip(header, vals))


def read_csv(path):
    import csv
    with open(path, newline="") as fh:
        for r in csv.DictReader(fh):
            yield {k: (v or "").strip() for k, v in r.items()}


def main():
    if len(sys.argv) not in (2, 3):
        sys.exit("usage: mitelman_recab_to_summary.py mitelman_db_dir/ [xy_rows_supplement.csv] > summary.tsv")
    d = sys.argv[1]
    xy_supplement = sys.argv[2] if len(sys.argv) == 3 else None

    names = {}
    for r in read_table(os.path.join(d, "KODER.TXT.DATA")):
        if r["KodTyp"] in ("MORPH", "TOP"):
            names[(r["KodTyp"], r["Kod"])] = r["Kortnamn"]

    rows = list(read_table(os.path.join(d, "RECAB.TXT.DATA")))
    if xy_supplement:
        if any(r["Chromosome"] in ("X", "Y") for r in rows):
            sys.stderr.write("RECAB has X/Y rows; ignoring supplement " + xy_supplement + "\n")
        else:
            supp = list(read_csv(xy_supplement))
            sys.stderr.write(f"adding {len(supp)} X/Y rows from {xy_supplement}\n")
            rows += supp

    seen = set()
    counts = collections.defaultdict(collections.Counter)
    for r in rows:
        if "::" not in r["Gene"]:
            continue
        key = (r["Abnormality"], r["Morph"], r["Topo"], r["Gene"])
        if key in seen:
            continue
        seen.add(key)

        label = names.get(("MORPH", r["Morph"]), r["Morph"]) or "NA"
        if r["Topo"]:
            label += ":" + names.get(("TOP", r["Topo"]), r["Topo"])
        label = re.sub(r"\s+", "_", label.strip())
        ncases = int(r["TotalCases"] or 0)

        pairs = set()
        for entry in r["Gene"].split(","):
            genes = [g.strip() for g in entry.split("::") if g.strip()]
            for a, b in zip(genes, genes[1:]):
                pairs.add(f"{a}--{b}")
        for p in pairs:
            counts[p][label] += ncases

    for fusion in sorted(counts):
        tt = counts[fusion]
        annot = ",".join(f"{t}={n}" for t, n in sorted(tt.items(), key=lambda x: (-x[1], x[0])))
        print(f"{fusion}\t{annot}")


if __name__ == "__main__":
    main()
