package DepMap;

## Loader for DepMap fusion calls (public 23Q4 release).
## Reconstructed Dec 2026 from the annotations it produced in the
## Mar 2024 GRCh38_gencode_v44 fusion_annot_lib.idx (token "DepMap2023").
##
## Input: gzipped tsv with header
##   FusionName  DepMap_ID  CCLEName  OncotreePrimaryDisease
## Annotation: sorted, unique CCLE cell line names, comma-delimited.

use strict;
use warnings;
use Carp;

sub load_data {
    my ($annotations_href, $fusions_file) = @_;

    print STDERR "-parsing $fusions_file\n";

    my %depmap_fusions;

    open (my $fh, "gunzip -c $fusions_file | ") or die "Error, cannot read from file: $fusions_file";
    my $header = <$fh>;
    unless ($header =~ /^FusionName\t/) {
        die "Error, unexpected header in $fusions_file: $header";
    }
    while (<$fh>) {
        unless (/\w/) { next; }
        chomp;
        my ($fusion_name, $depmap_id, $ccle_name, $disease) = split(/\t/);
        unless ($fusion_name && $ccle_name) {
            die "Error, cannot parse line: $_";
        }
        $depmap_fusions{$fusion_name}->{$ccle_name} = 1;
    }
    close $fh;

    foreach my $fusion (keys %depmap_fusions) {
        my $annot_str = join(",", sort keys %{$depmap_fusions{$fusion}});
        $annotations_href->{$fusion}->{COMPLEX}->{"DepMap2023"} = $annot_str;
        $annotations_href->{$fusion}->{SIMPLE}->{"DepMap2023"} = 1;
    }

    return;
}

1; #EOM
