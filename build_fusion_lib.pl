#!/usr/bin/env perl

use strict;
use warnings;
use Carp;
use FindBin;
use lib ("$FindBin::Bin/PerlLib");
use Getopt::Long qw(:config posix_default no_ignore_case bundling pass_through);
use File::Basename;
use JSON::XS;

my $fusion_annot_lib = "$FindBin::Bin/fusion_lib_data";


main: {

    
    my $build_info_file = $ARGV[0] || "$fusion_annot_lib/__build_info.txt";
    if (! -s $build_info_file) {
        die "Error, cannot locate the build info file: $build_info_file";
    }
    
    &build_index($build_info_file);
    
    exit(0);
}

####
sub build_index {
    my ($build_info_file) = @_;
    
    my %annotations;

    my @build_info = &parse_build_info($build_info_file);


    # I might resurrect the custom import functionality later
    
    #if ($custom_import) {
    #    
    #    require $custom_import;
    #
    #    my $module_name = basename($custom_import);
    #    $module_name =~ s/\.pm$//;
    #    
    #    my $load_function = join("::", $module_name, "load_data");
    #    no strict 'refs';
    #    &$load_function(\%annotations);
    #}
    
    
    foreach my $info_aref (@build_info) {
        
        my ($dat_file, $module_file) = @$info_aref;

        ## load module, parse dat file
        my $module_file_path = "$fusion_annot_lib/$module_file";
        
        require $module_file_path;
        
        my $module_name = basename($module_file);
        $module_name =~ s/\.pm$//;
        
        my $load_function = join("::", $module_name, "load_data");

        my $dat_file_full_path = "$fusion_annot_lib/$dat_file";

        no strict 'refs';
        &$load_function(\%annotations, $dat_file_full_path);
        
    }

    my $renames_file = "$fusion_annot_lib/data/gene_renames/gene_symbol_renames.tsv";
    if (-s $renames_file) {
        &add_renamed_gene_pair_keys(\%annotations, $renames_file);
    }
    
    print STDERR "-generating report.\n";
    
    ## build the index file
    {
        
        
        
        # generate tab file
                
        foreach my $gene_pair (sort keys %annotations) {

            my @simple_annots;
            if (exists $annotations{$gene_pair}->{SIMPLE}) {
                @simple_annots = keys %{$annotations{$gene_pair}->{SIMPLE}};
            }
            my $complex_annots_href = {};
            if (exists $annotations{$gene_pair}->{COMPLEX}) {
                $complex_annots_href = $annotations{$gene_pair}->{COMPLEX};
            }

            my ($geneA, $geneB) = split(/--/, $gene_pair);
            
            my $simple_json = ".";
            if (@simple_annots) {
                $simple_json = encode_json([@simple_annots]);
                $complex_annots_href->{ATTS} = [@simple_annots];
                
            }

            my $complex_json = ".";
            if (%$complex_annots_href)  {
                $complex_json = encode_json($complex_annots_href);
            }
            
            print join("\t", $gene_pair, $simple_json, $complex_json) . "\n";
        }
    }
    print STDERR "Done.\n\n";
    
    exit(0);

}


####
sub add_renamed_gene_pair_keys {
    my ($annotations_href, $renames_file) = @_;

    # Give each gene-pair annotation under the older and current symbols of
    # both genes, so the lib serves genome libs built on any GENCODE release.
    # Original keys are kept. An alias key gets every tag it lacks from the
    # source key(s), and COMPLEX RENAMED_FROM lists the source key(s).
    # HGNC_GENEFAM is not carried over: it pairs every member of each gene
    # family, and aliasing it would add ~13M keys.

    my %skip_tags = ('HGNC_GENEFAM' => 1);

    print STDERR "-adding renamed gene pair keys from $renames_file\n";

    my %class; # symbol -> { symbol, all equivalent symbols }
    open (my $fh, $renames_file) or confess "Error, cannot open $renames_file";
    while (<$fh>) {
        chomp;
        if (/^old_symbol\t/ || /^\#/) { next; }
        my ($old, $new) = split(/\t/);
        $class{$new}->{$new} = 1;
        $class{$new}->{$old} = 1;
    }
    close $fh;
    foreach my $new (keys %class) {
        foreach my $old (keys %{$class{$new}}) {
            $class{$old} = $class{$new} unless $old eq $new;
        }
    }

    my %additions; # alias key -> source key -> 1
    foreach my $pair (keys %$annotations_href) {
        my @genes = split(/--/, $pair);
        next unless (scalar(@genes) == 2 && $genes[0] ne "" && $genes[1] ne "");
        my ($geneA, $geneB) = @genes;
        next unless (exists $class{$geneA} || exists $class{$geneB});
        my $src_struct = $annotations_href->{$pair};
        next unless grep { ! $skip_tags{$_} }
            (keys %{$src_struct->{SIMPLE} || {}}, keys %{$src_struct->{COMPLEX} || {}});
        my @A = exists $class{$geneA} ? keys %{$class{$geneA}} : ($geneA);
        my @B = exists $class{$geneB} ? keys %{$class{$geneB}} : ($geneB);
        foreach my $a (@A) {
            foreach my $b (@B) {
                my $alias = "$a--$b";
                next if $alias eq $pair;
                $additions{$alias}->{$pair} = 1;
            }
        }
    }

    my ($num_new, $num_extended) = (0, 0);
    foreach my $alias (sort keys %additions) {
        my $existed = exists $annotations_href->{$alias};
        my %contributed;
        foreach my $src (sort keys %{$additions{$alias}}) {
            my $src_struct = $annotations_href->{$src};
            if (exists $src_struct->{SIMPLE}) {
                foreach my $tag (keys %{$src_struct->{SIMPLE}}) {
                    next if $skip_tags{$tag};
                    next if exists $annotations_href->{$alias}->{SIMPLE}->{$tag};
                    $annotations_href->{$alias}->{SIMPLE}->{$tag} = $src_struct->{SIMPLE}->{$tag};
                    $contributed{$src} = 1;
                }
            }
            if (exists $src_struct->{COMPLEX}) {
                foreach my $tag (keys %{$src_struct->{COMPLEX}}) {
                    next if ($tag eq 'RENAMED_FROM' || $tag eq 'ATTS' || $skip_tags{$tag});
                    next if exists $annotations_href->{$alias}->{COMPLEX}->{$tag};
                    $annotations_href->{$alias}->{COMPLEX}->{$tag} = $src_struct->{COMPLEX}->{$tag};
                    $contributed{$src} = 1;
                }
            }
        }
        if (%contributed) {
            $annotations_href->{$alias}->{COMPLEX}->{RENAMED_FROM} = join(",", sort keys %contributed);
            if ($existed) { $num_extended++; } else { $num_new++; }
        }
    }
    print STDERR "-rename aliases: $num_new new gene pair keys, $num_extended existing keys extended\n";

    return;
}


####
sub parse_build_info {
    my ($build_info_file) = @_;

    my @build_info;
    
    open (my $fh, $build_info_file) or die "Error, cannot open file $build_info_file";
    while (<$fh>) {
        chomp;
        if (/^\#/) { next; }
        unless (/\w/) { next; }
        my ($filename, $module) = split(/\s+/);
        push (@build_info, [$filename, $module]);
    }
    close $fh;

    return(@build_info);
}

