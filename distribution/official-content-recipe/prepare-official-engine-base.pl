#!/usr/bin/perl
# SPDX-License-Identifier: GPL-2.0-or-later
# Fetch Recoil's unchanged base resources directly from Recoil's official source.
use strict;
use warnings;
use Digest::SHA qw(sha256_hex);
use Compress::Zlib qw(crc32);
use JSON::PP qw(decode_json);
use File::Path qw(make_path);
use File::Temp qw(tempdir tempfile);
use File::Basename qw(dirname);
use Cwd qw(abs_path);
use Fcntl qw(:flock);

my ($mode,$assets,$manifest,$fixture)=@ARGV;
die "Usage: prepare-official-engine-base.pl prepare|fixture ASSETS MANIFEST [FIXTURE_ZIP]\n" unless defined($manifest) && ($mode eq 'prepare' || ($mode eq 'fixture' && defined($fixture)));
sub need { die "$_[1]\n" unless $_[0]; }
sub raw { open my $f,'<:raw',$_[0] or die "Read $_[0]: $!\n"; local $/; my $b=<$f>; close $f; return $b // ''; }
sub file_digest {
    my ($path)=@_;
    return unless -f $path && !-l $path;
    open my $f,'<:raw',$path or return;
    my $hex=eval { Digest::SHA->new(256)->addfile($f)->hexdigest };
    close $f or return;
    return $hex;
}
sub matches_members {
    my ($path,$members)=@_;
    return 0 unless -f $path && !-l $path;
    # Bundled with the macOS system Perl. Load only for an unsealed cache.
    require Archive::Zip;
    no warnings 'once';
    local $Archive::Zip::ErrorHandler=sub {
        my $reason=$_[0]; chomp $reason;
        warn "Recoil cache $path: $reason\n";
    };
    my $z=Archive::Zip->new;
    return 0 unless $z->read($path) == Archive::Zip::AZ_OK();
    my @entries=$z->members;
    return 0 unless @entries == keys(%$members);
    my %seen;
    for my $entry (@entries) {
        my $n=$entry->fileName;
        return 0 if $seen{$n}++ || !exists($members->{$n}) || $entry->isDirectory || $entry->isSymbolicLink || $entry->isEncrypted;
        my $limit=$entry->uncompressedSize;
        my $expected_crc=$entry->crc32;
        return 0 if $limit > 32*1024*1024; # The largest member of this pinned set is under 5 MiB.
        $entry->desiredCompressionMethod(Archive::Zip::COMPRESSION_STORED());
        return 0 unless $entry->rewindData == Archive::Zip::AZ_OK() && $entry->fileName eq $n;
        my $hash=Digest::SHA->new(256);
        my ($size,$crc)=(0,0);
        while (1) {
            my ($buf,$status)=$entry->readChunk(16384);
            return 0 unless $status==Archive::Zip::AZ_OK() || $status==Archive::Zip::AZ_STREAM_END();
            $size+=length($$buf);
            return 0 if $size>$limit;
            $hash->add($$buf);
            $crc=crc32($$buf,$crc);
            last if $status==Archive::Zip::AZ_STREAM_END();
        }
        return 0 unless $size==$limit && $crc==$expected_crc && $hash->hexdigest eq $members->{$n};
    }
    return 1;
}
sub run { system(@_)==0 or die "Command failed: $_[0]\n"; }
sub safe { my ($n)=@_; return length($n)>0 && $n !~ m{(^/|\\|\0|(?:^|/)\.\.?(/|$))}; }
my $pin='c90132444ae43a9f5d2a31b4f3b694189c63a197c5cea0013164f460f5b93129';
my $b=raw($manifest); need(sha256_hex($b) eq $pin,'Base member manifest hash mismatch');
my $m=decode_json($b); my $commit='01efdf43121dfd40d105649ef7eb89a8804662d9';
need($m->{officialCommit} eq $commit,'Unexpected Recoil source');
make_path("$assets/base"); $assets=abs_path($assets);
open my $lock,'>>',"$assets/base/.metal4-recoil-base.lock" or die "Lock: $!\n"; flock($lock,LOCK_EX) or die "Lock: $!\n";
my $marker="$assets/base/.metal4-recoil-01efdf4-ready";
my $integrity="$assets/base/.metal4-recoil-01efdf4-integrity";
# The legacy marker records past completion. Keep its format for downgrade
# compatibility and seal the verified bytes independently.
my @paths=((map {"$assets/base/$_->{archive}"} @{$m->{archives}}), (map {"$assets/$_->{destination}"} @{$m->{loose}}));
sub digests { return map { file_digest($_) // '-' } @paths; }
sub seal { return join("\n",$pin,'verified-cache-v2',@_)."\n"; }
sub marker_bytes {
    my ($path)=@_;
    return '' unless -f $path && !-l $path;
    return eval { raw($path) } // '';
}
sub write_marker {
    my ($path,$contents)=@_;
    my ($f,$tmp)=tempfile('.metal4-recoil-ready-XXXXXX',DIR=>dirname($path),UNLINK=>1);
    print $f $contents or die "Write marker: $!\n";
    close $f or die "Close marker: $!\n";
    rename($tmp,$path) or die "Publish marker: $!\n";
}
sub write_seal {
    my (@hashes)=@_;
    need(!(grep {$_ eq '-'} @hashes),'Missing file for Recoil readiness seal');
    write_marker($integrity,seal(@hashes));
    write_marker($marker,"$pin\n") unless marker_bytes($marker) eq "$pin\n";
}
my %repair=map {$_=>1} @paths;
if ($mode eq 'prepare') {
    my @hashes=digests();
    if (!grep {$_ eq '-'} @hashes) {
        if (marker_bytes($marker) eq "$pin\n" && marker_bytes($integrity) eq seal(@hashes)) {
            print "BAR Metal4: Recoil base assets already prepared.\n";
            exit 0;
        }
    }
    for my $a (@{$m->{archives}}) {
        my $path="$assets/base/$a->{archive}";
        delete $repair{$path} if eval { matches_members($path,$a->{members}) };
    }
    for my $a (@{$m->{loose}}) {
        my $path="$assets/$a->{destination}";
        delete $repair{$path} if (file_digest($path) // '-') eq $a->{sha256};
    }
    unless (%repair) {
        write_seal(@hashes);
        print "BAR Metal4: Recoil base assets verified locally; download not needed.\n";
        exit 0;
    }
    print "BAR Metal4: ".scalar(keys %repair)." missing or damaged Recoil base file(s); repairing from official sources.\n";
}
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
    next unless $repair{"$assets/base/$name"};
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
    next unless $repair{"$assets/$destination"};
    need(safe($source) && safe($destination),'Unsafe loose resource path');
    my $p="$extract/$prefix/cont/$source";
    need(-f $p && !-l $p && sha256_hex(raw($p)) eq $a->{sha256},'Loose official resource mismatch');
    push @generated,[$p,"$assets/$destination"];
}
# Only publish after all exact official members have verified.
for my $p (@generated) { make_path(dirname($p->[1])); rename($p->[0],$p->[1]) or die "Publish $p->[1]: $!\n"; }
write_seal(digests());
print "BAR Metal4: exact official Recoil member sets prepared locally.\n";
