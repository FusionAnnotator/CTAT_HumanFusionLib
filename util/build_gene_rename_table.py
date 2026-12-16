#!/usr/bin/env python3
"""
Build the gene symbol rename table used by build_fusion_lib.pl to give each
fusion annotation under both older and current gene names.

Evidence:
  HGNC      prev_symbol -> symbol, from hgnc_complete_set.txt(.gz)
            (alias_symbol is NOT used: aliases are often shared or reused)
  GENCODE   the same Ensembl gene id (version stripped) named differently in
            an older and a newer GENCODE release

usage:
  build_gene_rename_table.py --hgnc hgnc_complete_set.txt.gz \\
      --gencode v19:gencode.v19.annotation.gtf.gz \\
      --gencode v22:ref_annot.gtf.gene_spans ... \\
      --gencode v49:ref_annot.gtf.gene_spans  > gene_symbol_renames.tsv

List --gencode releases oldest to newest; the last one defines the current
names. Each file may be a GENCODE gtf(.gz) (gene records) or a CTAT
ref_annot.gtf.gene_spans file.

Output (tab-delimited, header line):
  old_symbol  current_symbol  evidence (HGNC and/or GENCODE)

A rename old -> new is kept only if
  - old resolves to exactly one current symbol across all evidence,
  - old is not itself a current symbol (HGNC or newest GENCODE), and
  - old is not used for more than one gene id within any GENCODE release.
Chains (A -> B -> C) are resolved to the current symbol.
"""

import sys, gzip, re, argparse, collections


def opener(path):
    return gzip.open(path, "rt") if path.endswith(".gz") else open(path)


def read_gene_names(path):
    """return dict: ensg (no version, PAR_Y kept distinct) -> gene name"""
    names = {}
    with opener(path) as fh:
        for line in fh:
            if line.startswith("#"):
                continue
            v = line.rstrip("\n").split("\t")
            if len(v) >= 9 and v[2] == "gene":
                gid = re.search(r'gene_id "([^"]+)"', v[8]).group(1)
                m = re.search(r'gene_name "([^"]+)"', v[8])
                if not m:
                    continue
                name = m.group(1)
            elif len(v) == 7 and v[0].startswith("ENSG"):
                gid, name = v[0], v[5]
            else:
                continue
            if "PAR_Y" in gid:
                continue
            names[gid.split(".")[0]] = name
    return names


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--hgnc", required=True)
    ap.add_argument("--gencode", action="append", required=True,
                    help="label:path, oldest to newest")
    args = ap.parse_args()

    # HGNC
    hgnc_current = set()
    hgnc_prev = collections.defaultdict(set)
    with opener(args.hgnc) as fh:
        header = fh.readline().rstrip("\n").split("\t")
        i_sym, i_prev = header.index("symbol"), header.index("prev_symbol")
        for line in fh:
            v = line.rstrip("\n").split("\t")
            hgnc_current.add(v[i_sym])
            for p in v[i_prev].strip('"').split("|"):
                if p:
                    hgnc_prev[p].add(v[i_sym])

    # GENCODE
    releases = []
    for spec in args.gencode:
        label, path = spec.split(":", 1)
        sys.stderr.write(f"reading {label}: {path}\n")
        releases.append((label, read_gene_names(path)))

    newest_label, newest = releases[-1]
    current = hgnc_current | set(newest.values())

    # names used for >1 gene id within a release are ambiguous
    ambiguous = set()
    for label, names in releases:
        c = collections.Counter(names.values())
        ambiguous |= {n for n, k in c.items() if k > 1}

    edges = collections.defaultdict(lambda: collections.defaultdict(set))  # old -> new -> evidence
    for p, syms in hgnc_prev.items():
        for s in syms:
            edges[p][s].add("HGNC")
    for i, (label_i, names_i) in enumerate(releases[:-1]):
        for label_j, names_j in releases[i + 1:]:
            for gid, old in names_i.items():
                new = names_j.get(gid)
                if new and new != old:
                    edges[old][new].add("GENCODE")

    def resolve(name, seen=()):
        """follow renames to current symbols; returns set of current names"""
        if name in current:
            return {name}
        if name in seen or name not in edges:
            return set()
        out = set()
        for nxt in edges[name]:
            out |= resolve(nxt, seen + (name,))
        return out

    print("old_symbol\tcurrent_symbol\tevidence")
    kept = skipped_ambig = skipped_current = 0
    for old in sorted(edges):
        if old in current:
            skipped_current += 1
            continue
        if old in ambiguous:
            skipped_ambig += 1
            continue
        targets = resolve(old)
        if len(targets) != 1:
            skipped_ambig += 1
            continue
        new = targets.pop()
        if new in ambiguous:
            skipped_ambig += 1
            continue
        ev = sorted(set().union(*edges[old].values()))
        print(f"{old}\t{new}\t{','.join(ev)}")
        kept += 1

    sys.stderr.write(f"{kept} renames kept; skipped {skipped_current} old names that are current symbols, "
                     f"{skipped_ambig} ambiguous\n")


if __name__ == "__main__":
    main()
