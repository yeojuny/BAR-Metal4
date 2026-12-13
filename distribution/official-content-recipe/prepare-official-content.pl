#!/usr/bin/perl
# SPDX-License-Identifier: GPL-2.0-or-later
# Prepare a locally modified game from exact official Rapid content.
use strict;
use warnings;
use Digest::MD5 qw(md5 md5_hex);
use Digest::SHA qw(sha256_hex);
use Compress::Zlib qw(crc32);
use IO::Uncompress::Gunzip qw(gunzip $GunzipError);
use IO::Compress::Gzip qw(gzip $GzipError);
use JSON::PP qw(decode_json);
use File::Path qw(make_path);
use File::Basename qw(dirname);
use File::Copy qw(copy);
use File::Temp qw(tempdir tempfile);
use Fcntl qw(:flock);
use Cwd qw(abs_path);
use FindBin qw($RealBin);

my ($mode,$assets,$delta,$recipe,$downloader,$option) = @ARGV;
die "Usage: prepare-official-content.pl prepare|fixture ASSETS DELTA RECIPE DOWNLOADER [--with-raptor]\n"
    unless defined($downloader) && ($mode eq 'prepare' || $mode eq 'fixture') &&
           (@ARGV==5 || (@ARGV==6 && $mode eq 'prepare' && $option eq '--with-raptor'));
my $official_id = 'a7b2df69815a696e59ced8c58ae2c3f1';
my $target_id = 'c01da4fc5d8da54d49fed89168cac647';
my $official_sha = '053a58c79bb648b7fae454ca070d7c04a3792c93321b4d9146fa1167b9a6dcba';
my $target_sha = '5ac794a004a8d3a60fd5a5455515c018828d1c29c5ecd2fbcb3bce948b50ea36';
my $recipe_sha = '32147bd9736ebe0e9b549b923e25e0422968197174500e7b91043f410ee4b9ba';
my $versions_sha = '612cbb6ae3565f50b0dfc1f1508a33bc5dba484198fe2164d39223afa4c42ce0';
my $master = 'https://repos-cdn.beyondallreason.dev/repos.gz';
my $tag = 'byar:git:a61703336e586233f242376ec3b7855d00855ff5';

sub require_ok { die "$_[1]\n" unless $_[0]; }
sub slurp { open my $f,'<:raw',$_[0] or die "Read $_[0]: $!\n"; local $/; my $b=<$f>; close $f; return $b // ''; }
sub pinned { my ($path,$hash)=@_; my $b=slurp($path); require_ok(sha256_hex($b) eq $hash,"Hash mismatch: $path"); return $b; }
sub run { system(@_) == 0 or die "Command failed: $_[0]\n"; }
sub safe_name { my ($n)=@_; return length($n)>0 && $n !~ m{(^/|\\|\0|(?:^|/)\.\.?(/|$))}; }
sub atomic_write {
    my ($path,$bytes)=@_;
    make_path(dirname($path));
    my ($f,$tmp)=tempfile('.metal4-XXXXXX',DIR=>dirname($path),UNLINK=>1);
    binmode($f); print $f $bytes or die "Write $tmp: $!\n"; close $f or die "Close $tmp: $!\n";
    rename($tmp,$path) or die "Publish $path: $!\n";
}
sub pool_path { my ($root,$id)=@_; require_ok($id =~ /^[0-9a-f]{32}$/,'Invalid object id'); return "$root/pool/".substr($id,0,2)."/".substr($id,2).".gz"; }
sub read_sdp {
    my ($path,$id,$pin)=@_; my $compressed=pinned($path,$pin); my $raw='';
    gunzip(\$compressed=>\$raw) or die "SDP decode: $GunzipError\n";
    my ($pos,%names,%objects)=(0); my $h=Digest::MD5->new;
    while ($pos < length($raw)) {
        my $len=ord(substr($raw,$pos++,1)); require_ok($pos+$len+24 <= length($raw),'Truncated SDP');
        my $n=substr($raw,$pos,$len); $pos+=$len;
        my $digest=substr($raw,$pos,16); my ($crc,$size)=unpack('NN',substr($raw,$pos+16,8)); $pos+=24;
        require_ok(safe_name($n) && !exists($names{$n}),'Invalid or duplicate SDP name');
        my $hex=unpack('H*',$digest); my $rec=[$hex,$crc,$size];
        if (exists $objects{$hex}) { require_ok(join(',',@{$objects{$hex}}) eq join(',',@$rec),'Conflicting object identity'); }
        $objects{$hex}=$rec; $names{$n}=$rec; $h->add(md5($n),$digest);
    }
    require_ok($h->hexdigest eq $id,'SDP identity mismatch'); return (\%names,\%objects);
}
sub raw_verified {
    my ($p,$rec)=@_;
    my $raw=''; gunzip($p=>\$raw,Strict=>1) or die "Decode $p: $GunzipError\n";
    require_ok(length($raw)==$rec->[2] && md5_hex($raw) eq $rec->[0] && crc32($raw)==$rec->[1],"Bad object $rec->[0]");
    return $raw;
}
sub verify_pool {
    my ($path,$rec)=@_;
    my $z=IO::Uncompress::Gunzip->new($path,Strict=>1) or die "Decode $path: $GunzipError\n";
    my ($size,$crc)=(0,0); my $h=Digest::MD5->new;
    while (1) {
        my $buf=''; my $n=$z->read($buf,262144); require_ok(defined($n) && $n>=0,"Read $path: $GunzipError"); last if !$n;
        $size+=$n; require_ok($size <= $rec->[2],"Oversized object $rec->[0]"); $crc=crc32($buf,$crc); $h->add($buf);
    }
    require_ok($z->close && $size==$rec->[2] && $crc==$rec->[1] && $h->hexdigest eq $rec->[0],"Corrupt object $rec->[0]");
}
make_path("$assets/packages","$assets/pool");
$assets=abs_path($assets); $delta=abs_path($delta); $recipe=abs_path($recipe);
open my $lock,'>>',"$assets/.metal4-official-install.lock" or die "Lock: $!\n"; flock($lock,LOCK_EX) or die "Lock: $!\n";
my $marker="$assets/.metal4-official-a617-c01da4fc-ready";
my $expected_marker="$official_sha\n$target_sha\n$recipe_sha\n";
my $target_file="$delta/assets/packages/$target_id.sdp";
my ($target_names,$target_objects)=read_sdp($target_file,$target_id,$target_sha);
my $manifest=decode_json(pinned("$recipe/residual-members.json",$recipe_sha));
pinned("$recipe/residual-code-only.patch",$manifest->{patchSHA256});
pinned("$delta/versions.gz",$versions_sha);
# This lexical closure shares only this invocation's checked IDs; its caller
# still holds the original asset-root install lock. A fresh launch starts over.
my $finish = sub {
    return unless defined $option;
    eval {
        require "$RealBin/../prepare-raptor-content.pl";
        BAR::RaptorContent::apply_delta($assets, dirname($delta).'/raptor-content-delta', $target_id, $target_objects);
        BAR::RaptorContent::apply_delta($assets, dirname($delta).'/selection-audio-delta', undef, undef, 'selection_audio');
        1;
    } or do { print STDERR ($@ || "Raptor preparation failed\n"); exit 78; };
};
my $official_file="$assets/packages/$official_id.sdp";
if ($mode eq 'prepare') {
    if (-f $marker && -f "$assets/packages/$target_id.sdp" && -f $official_file &&
        slurp($marker) eq $expected_marker &&
        sha256_hex(slurp("$assets/packages/$target_id.sdp")) eq $target_sha &&
        sha256_hex(slurp($official_file)) eq $official_sha &&
        !grep {!-f pool_path($assets,$_)} keys(%$target_objects)) {
        print "BAR Metal4: official content already verified.\n"; $finish->(); exit 0;
    }
    # Exact official Rapid tag, official BAR master; do not inherit certificate bypass or repo overrides.
    local %ENV=%ENV; delete @ENV{qw(PRD_DISABLE_CERT_CHECK PRD_RAPID_USE_STREAMER PRD_HTTP_SEARCH_URL)};
    $ENV{PRD_RAPID_REPO_MASTER}=$master;
    # Match the official BAR lobby transport defaults. This downloader's
    # literal "false" selects verified HTTPS pool-object downloads.
    $ENV{PRD_RAPID_USE_STREAMER}='false';
    $ENV{PRD_HTTP_SEARCH_URL}='https://files-cdn.beyondallreason.dev/find';
    require_ok(-x $downloader,"Bundled downloader missing");
    print "BAR Metal4: downloading the pinned official BAR game. This can take several minutes.\n";
    run($downloader,'--filesystem-writepath',$assets,'--download-game',$tag);
}
my ($origin_names,$origin_objects)=read_sdp($official_file,$official_id,$official_sha);
require_ok(keys(%$origin_objects)==17942 && keys(%$target_objects)==17944,'Unexpected package census');
my $work=tempdir('metal4-code-XXXXXX',DIR=>$assets,CLEANUP=>1);
my %generated;
for my $row (@{$manifest->{rows}}) {
    my $name=$row->{path}; require_ok(safe_name($name) && $name =~ /\.(?:lua|as|json)$/,'Invalid patch path');
    my $rec=$target_names->{$name}; require_ok(defined($rec) && $rec->[0] eq $row->{candidateObject} && $rec->[2]==$row->{size},'Patch target mismatch');
    make_path(dirname("$work/$name"));
    if (defined($row->{officialObject})) {
        my $src=$origin_names->{$name}; require_ok(defined($src) && $src->[0] eq $row->{officialObject},'Patch source mismatch');
        atomic_write("$work/$name",raw_verified(pool_path($assets,$src->[0]),$src));
    } else { require_ok(!exists($origin_names->{$name}),'Unexpected original path'); }
}
my $cwd=abs_path('.'); chdir($work) or die "Chdir: $!\n";
run('/usr/bin/patch','-p1','-f','-s','-i',"$recipe/residual-code-only.patch");
chdir($cwd) or die "Chdir: $!\n";
for my $row (@{$manifest->{rows}}) {
    my $name=$row->{path}; my $rec=$target_names->{$name}; my $raw=pinned("$work/$name",$row->{rawSHA256});
    require_ok(length($raw)==$rec->[2] && md5_hex($raw) eq $rec->[0] && crc32($raw)==$rec->[1],'Generated object mismatch');
    my $packed=''; gzip(\$raw=>\$packed,Time=>0) or die "Gzip: $GzipError\n";
    atomic_write(pool_path($assets,$rec->[0]),$packed); $generated{$rec->[0]}=1;
}
require_ok(keys(%generated)==29,'Unexpected generated object count');
my (%from_official,%from_delta);
for my $id (sort keys %$target_objects) {
    my $rec=$target_objects->{$id};
    if (exists $origin_objects->{$id}) {
        $from_official{$id}=1;
    } elsif ($generated{$id}) {
        verify_pool(pool_path($assets,$id),$rec);
    } else {
        my $src=pool_path("$delta/assets",$id); require_ok(-f $src,"Missing code delta object $id");
        verify_pool($src,$rec); atomic_write(pool_path($assets,$id),slurp($src)); $from_delta{$id}=1;
    }
}
require_ok(keys(%from_official)==17887 && keys(%from_delta)==28,'Unexpected object closure');
print "BAR Metal4: closure verified: 17887 official + 28 bundled + 29 reconstructed.\n";
if ($mode eq 'fixture') {
    print "Fixture: no full content validation or ready marker.\n"; exit 0;
}
for my $id (sort keys %$target_objects) { verify_pool(pool_path($assets,$id),$target_objects->{$id}); }
# Package index is installed only after every required adjacent pool object verifies.
atomic_write("$assets/packages/$target_id.sdp",pinned($target_file,$target_sha));
# The app also carries this exact custom Rapid row in its bundled engine data;
# preserve the existing mutable official versions file if present.
my $versions="$assets/rapid/repos-cdn.beyondallreason.dev/byar/versions.gz";
unless (-f $versions) { atomic_write($versions,pinned("$delta/versions.gz",$versions_sha)); }
atomic_write($marker,$expected_marker);
print "BAR Metal4: verified complete target package $target_id.\n";
$finish->();
