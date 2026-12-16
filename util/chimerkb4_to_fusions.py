#!/usr/bin/env python3
"""
Convert the ChimerDB 4.1 ChimerKB table to the ChimerKB loader format
(one fusion per line: "| GeneA | GeneB |").

Input:  ChimerKB4.tsv (tab-delimited export of ChimerKB4.xlsx from
        https://www.kobic.re.kr/chimerdb/downloads?name=ChimerKB4.xlsx)
        hgnc_complete_set.txt(.gz)

Gene names are taken from H_gene / T_gene. Names matching an HGNC current or
previous symbol (case-insensitive) get HGNC's spelling, so mixed-case symbols
such as C2orf44 keep their case (FusionAnnotator lookups are case-sensitive).
Locus names ending in '@' (IgH@ -> IGH@) are uppercased to match the CTAT
superlocus names. Other names are kept as given; empty names and names
containing spaces are dropped.
"""
import sys, csv, gzip

def opener(p):
    return gzip.open(p, "rt") if p.endswith(".gz") else open(p)

def main():
    if len(sys.argv) != 3:
        sys.exit("usage: chimerkb4_to_fusions.py ChimerKB4.tsv hgnc_complete_set.txt[.gz] > ChimerKB4.1.fusions")
    kb_file, hgnc_file = sys.argv[1:]

    spelling = {}
    with opener(hgnc_file) as fh:
        header = fh.readline().rstrip("\n").split("\t")
        i_sym, i_prev = header.index("symbol"), header.index("prev_symbol")
        prev = {}
        for line in fh:
            v = line.rstrip("\n").split("\t")
            spelling[v[i_sym].upper()] = v[i_sym]
            for p in v[i_prev].strip('"').split("|"):
                if p:
                    prev.setdefault(p.upper(), p)
    for k, v in prev.items():
        spelling.setdefault(k, v)

    def norm(g):
        g = g.strip()
        if not g or " " in g:
            return None
        if g.endswith("@"):
            return g.upper()
        return spelling.get(g.upper(), g)

    pairs, dropped = set(), 0
    with open(kb_file, newline="", encoding="utf-8") as fh:
        for r in csv.DictReader(fh, delimiter="\t"):
            a, b = norm(r["H_gene"]), norm(r["T_gene"])
            if a and b:
                pairs.add((a, b))
            else:
                dropped += 1
    for a, b in sorted(pairs):
        print(f"| {a} | {b} |")
    sys.stderr.write(f"{len(pairs)} fusion pairs; {dropped} rows dropped (empty or unparseable gene name)\n")

if __name__ == "__main__":
    main()
