package DepMap;

## Loader for DepMap fusion calls (DepMap Public 26Q3, OmicsFusionFiltered.csv).
##
## Citation: DepMap, Broad (2026). DepMap Public 26Q3. Dataset. depmap.org
##
## Input: the gzipped OmicsFusionFiltered csv. Model.csv.gz (DepMap model
## annotations) must sit in the same directory; it names the cell lines.
##
## Only rows with IsDefaultEntryForModel = Yes and FFPM >= $MIN_FFPM are used. Fusions are keyed
## Gene1--Gene2 (5'--3'), not by CanonicalFusionName, which is alphabetical.
## Annotation (token DepMap26Q3): sorted unique cell line names, comma-delimited,
## using CCLEName, or StrippedCellLineName_LINEAGE when CCLEName is empty.
##
## The previous version of this loader (token DepMap2023) read a
## preprocessed 23Q4 table with columns FusionName, DepMap_ID, CCLEName,
## OncotreePrimaryDisease.

use strict;
use warnings;
use Carp;
use File::Basename;

## minimum fusion expression (fusion fragments per million total RNA-seq
## fragments); 26Q3 includes many weakly supported calls below this.
our $MIN_FFPM = 0.1;

sub load_data {
    my ($annotations_href, $fusions_file) = @_;

    print STDERR "-parsing $fusions_file\n";

    my $model_file = dirname($fusions_file) . "/Model.csv.gz";
    my %model_name = &_parse_model_names($model_file);

    my %depmap_fusions;

    my $reader = &_csv_reader($fusions_file);
    while (my $row = $reader->()) {
        next unless ($row->{IsDefaultEntryForModel} eq 'Yes');
        next unless ($row->{FFPM} =~ /\d/ && $row->{FFPM} >= $MIN_FFPM);
        my $model_id = $row->{ModelID};
        my ($gene1) = split(/\s+/, $row->{Gene1});
        my ($gene2) = split(/\s+/, $row->{Gene2});
        unless ($gene1 && $gene2 && $model_id) {
            confess "Error, cannot parse row: " . join(",", %$row);
        }
        my $cell_line = $model_name{$model_id} || $model_id;
        $depmap_fusions{"$gene1--$gene2"}->{$cell_line} = 1;
    }

    foreach my $fusion (keys %depmap_fusions) {
        my $annot_str = join(",", sort keys %{$depmap_fusions{$fusion}});
        $annotations_href->{$fusion}->{COMPLEX}->{"DepMap26Q3"} = $annot_str;
        $annotations_href->{$fusion}->{SIMPLE}->{"DepMap26Q3"} = 1;
    }

    return;
}


sub _parse_model_names {
    my ($model_file) = @_;

    my %names;
    my $reader = &_csv_reader($model_file);
    while (my $row = $reader->()) {
        my $name = $row->{CCLEName};
        unless ($name) {
            $name = join("_", $row->{StrippedCellLineName} || $row->{ModelID}, $row->{OncotreeLineage} || "");
            $name =~ s/_$//;
            $name = uc($name);
            $name =~ s/\W+/_/g;
        }
        $names{ $row->{ModelID} } = $name;
    }
    return(%names);
}


## minimal RFC4180 csv reader: quoted fields, doubled quotes, quoted newlines.
sub _csv_reader {
    my ($file) = @_;

    my $cmd = ($file =~ /\.gz$/) ? "gunzip -c $file | " : $file;
    open(my $fh, $cmd) or confess "Error, cannot read $file";

    my $next_record = sub {
        my $line = <$fh>;
        return undef unless defined $line;
        while ( (($line =~ tr/"//) % 2) && !eof($fh) ) {
            $line .= <$fh>;
        }
        $line =~ s/\r?\n$//;
        my @fields;
        while ($line =~ /\G(?:"((?:[^"]|"")*)"|([^,]*))(,|$)/g) {
            my $val = defined($1) ? $1 : $2;
            $val =~ s/""/"/g if defined $1;
            push (@fields, $val);
            last if $3 eq '';
        }
        return \@fields;
    };

    my $header = $next_record->() or confess "Error, empty file: $file";

    return sub {
        my $fields = $next_record->();
        return undef unless $fields;
        my %row;
        @row{@$header} = map { defined($_) ? $_ : "" } @$fields;
        return \%row;
    };
}

1; #EOM
