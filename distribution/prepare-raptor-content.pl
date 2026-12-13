#!/usr/bin/perl
# SPDX-License-Identifier: GPL-2.0-or-later
# Prepare a locally modified game from exact official Rapid content.
package BAR::RaptorContent;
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

# Combined preparation passes the verified baseline under the caller's content
# lock. No readiness marker or disk cache is trusted as proof of existence.
sub apply_delta {
    my ($assets,$delta,$checked_id,$checked_objects,$kind)=@_;
    my %policy=(
        raptor => ['b3d05c6c8ee98111767065df039d72bc8028ac618202da41a85290af9c4cae8e','luarules/gadgets/gfx_raptor_scum_gl4.lua','Raptor'],
        selection_audio => ['bb7f400472fd12dd3a5be6bba8d5f7e5f9bc9611296f48d7ed358dde1d3aaaaf','luarules/gadgets/snd_soundeffects.lua','selection audio'],
    );
    my $policy=$policy{$kind // 'raptor'} or die "Unknown built-in content delta
";
    my $m=decode_json(pinned("$delta/MANIFEST.json",$policy->[0]));
    my ($base,$target)=($m->{baselineSDP},$m->{targetSDP});
    my $file="$delta/packages/$target.sdp";
    if (defined $checked_id) { require_ok($checked_id eq $base, 'Unexpected checked baseline'); }
    my ($old_names,$old_objects)=read_sdp("$assets/packages/$base.sdp",$base,$m->{baseSHA256});
    my ($new_names,$new_objects)=read_sdp($file,$target,$m->{targetSHA256});
    require_ok(keys(%$old_names)==$m->{entryCount} && keys(%$new_names)==$m->{entryCount},"Invalid game delta entry count");
    my %changed=map { $_->{member}=>$_ } values %{$m->{files}};
    require_ok(keys(%changed)==2 && $changed{"modinfo.lua"} && $changed{$policy->[1]},"Invalid game delta scope");
    for my $n (keys %$old_names) {
        my $dest=$new_names->{$n}; require_ok(defined($dest),"Missing member");
        if (my $v=$changed{$n}) {
            require_ok($dest->[0] eq $v->{raw_md5} && $dest->[1]==$v->{crc32} && $dest->[2]==$v->{size} && $old_names->{$n}->[0] ne $dest->[0],"Unexpected changed member");
            my $source=pool_path($delta,$dest->[0]); verify_pool($source,$dest);
            my $destpath=pool_path($assets,$dest->[0]); my $bytes=pinned($source,$v->{sha256});
            if (!-f $destpath) { atomic_write($destpath,$bytes); } else { verify_pool($destpath,$dest); }
        } else {
            require_ok(join(",",@$dest) eq join(",",@{$old_names->{$n}}),"Unexpected archive edit");
        }
    }
    for my $id (keys %$new_objects) {
        next if defined($checked_id) && exists($checked_objects->{$id});
        require_ok(-f pool_path($assets,$id), "Missing package object");
    }
    my $package="$assets/packages/$target.sdp";
    if (!-f $package) { atomic_write($package,pinned($file,$m->{targetSHA256})); }
    else { pinned($package,$m->{targetSHA256}); }
    print "BAR Metal4: verified $policy->[2] delta $target.\n";
}

# Preserve standalone behavior: with no same-lock baseline, every target
# object is checked exactly as before.
unless (caller) {
    my ($assets,$delta)=@ARGV;
    die "usage: prepare-raptor-content ASSETS DELTA\n" unless @ARGV==2 && -d $assets && -d $delta;
    $assets=abs_path($assets); $delta=abs_path($delta);
    open my $lock,'>>',"$assets/.metal4-official-install.lock" or die "Lock: $!\n";
    flock($lock,LOCK_EX) or die "Lock: $!\n";
    apply_delta($assets,$delta);
}
1;
