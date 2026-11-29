#!/usr/bin/perl
# SPDX-License-Identifier: GPL-2.0-or-later
# Fetch Recoil's unchanged base resources directly from Recoil's official source.
use strict;
use warnings;
use Digest::SHA qw(sha256_hex);
use JSON::PP qw(decode_json);
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use File::Basename qw(dirname);
use Cwd qw(abs_path);
use Fcntl qw(:flock);

my ($mode,$assets,$manifest,$fixture)=@ARGV;
die "Usage: prepare-official-engine-base.pl prepare|fixture ASSETS MANIFEST [FIXTURE_ZIP]\n" unless defined($manifest) && ($mode eq 'prepare' || ($mode eq 'fixture' && defined($fixture)));
sub need { die "$_[1]\n" unless $_[0]; }
sub raw { open my $f,'<:raw',$_[0] or die "Read $_[0]: $!\n"; local $/; my $b=<$f>; close $f; return $b // ''; }
sub run { system(@_)==0 or die "Command failed: $_[0]\n"; }
sub safe { my ($n)=@_; return length($n)>0 && $n !~ m{(^/|\\|\0|(?:^|/)\.\.?(/|$))}; }
my $pin='c90132444ae43a9f5d2a31b4f3b694189c63a197c5cea0013164f460f5b93129';
my $b=raw($manifest); need(sha256_hex($b) eq $pin,'Base member manifest hash mismatch');
my $m=decode_json($b); my $commit='01efdf43121dfd40d105649ef7eb89a8804662d9';
need($m->{officialCommit} eq $commit,'Unexpected Recoil source');
make_path("$assets/base"); $assets=abs_path($assets);
open my $lock,'>>',"$assets/base/.metal4-recoil-base.lock" or die "Lock: $!\n"; flock($lock,LOCK_EX) or die "Lock: $!\n";
my $marker="$assets/base/.metal4-recoil-01efdf4-ready";
if ($mode eq 'prepare' && -f $marker && raw($marker) eq "$pin\n" && !(grep {!-f "$assets/base/$_->{archive}"} @{$m->{archives}}) && !(grep {!-f "$assets/$_->{destination}"} @{$m->{loose}})) { print "BAR Metal4: Recoil base assets already prepared.\n"; exit 0; }
my $work=tempdir('metal4-recoil-base-XXXXXX',DIR=>$assets,CLEANUP=>1);
my $archive="$work/recoil.zip";
if ($mode eq 'prepare') {
    print "BAR Metal4: downloading unmodified Recoil base resources from official GitHub.\n";
    run('/usr/bin/curl','--fail','--location','--proto','=https','--proto-redir','=https','--retry','2','--connect-timeout','30','--max-time','900','-o',$archive,"https://github.com/beyond-all-reason/RecoilEngine/archive/$commit.zip");
} else { $archive=abs_path($fixture); }
my $prefix="RecoilEngine-$commit";
my $extract="$work/extract"; make_path($extract);
run('/usr/bin/unzip','-q',$archive,"$prefix/cont/base/*",map({"$prefix/cont/$_->{source}"} @{$m->{loose}}),'-d',$extract);
my $cwd=abs_path('.'); my @generated;
for my $a (@{$m->{archives}}) {
    my $name=$a->{archive}; my $source=$a->{source};
    need(safe($name) && safe($source),'Unsafe base archive path');
    my $root="$extract/$prefix/cont/base/$source";
    my @members=sort keys %{$a->{members}};
    for my $n (@members) {
        need(safe($n) && -f "$root/$n" && !-l "$root/$n",'Missing or unsafe official resource');
        need(sha256_hex(raw("$root/$n")) eq $a->{members}{$n},"Official member mismatch: $n");
    }
    my $out="$work/$name"; make_path(dirname($out));
    chdir($root) or die "Chdir: $!\n";
    run('/usr/bin/zip','-q','-X',$out,@members);
    chdir($cwd) or die "Chdir: $!\n";
    run('/usr/bin/unzip','-tq',$out);
    push @generated,[$out,"$assets/base/$name"];
}
for my $a (@{$m->{loose}}) {
    my ($source,$destination)=($a->{source},$a->{destination});
    need(safe($source) && safe($destination),'Unsafe loose resource path');
    my $p="$extract/$prefix/cont/$source";
    need(-f $p && !-l $p && sha256_hex(raw($p)) eq $a->{sha256},'Loose official resource mismatch');
    push @generated,[$p,"$assets/$destination"];
}
# Only publish after all exact official members have verified.
for my $p (@generated) { make_path(dirname($p->[1])); rename($p->[0],$p->[1]) or die "Publish $p->[1]: $!\n"; }
open my $f,'>',"$marker.tmp" or die "Marker: $!\n"; print $f "$pin\n"; close $f or die "Marker: $!\n"; rename("$marker.tmp",$marker) or die "Marker: $!\n";
print "BAR Metal4: four exact official Recoil member sets prepared locally.\n";
