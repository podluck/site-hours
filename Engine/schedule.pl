#!/usr/bin/perl
use strict;
use warnings;
use Fcntl qw(:DEFAULT :flock);
use File::Temp qw(tempfile);
use File::Basename qw(dirname);
use JSON::PP qw(decode_json);

my $start = "# BEGIN app.sitehours.scheduler\n";
my $end   = "# END app.sitehours.scheduler\n";
my $hosts = '/private/etc/hosts';
my $config;

sub configure {
    my ($raw) = @_;
    die "Settings are too large\n" if length($raw) > 24000;
    my $c = decode_json($raw);
    die "Invalid schedule\n" unless ref($c) eq 'HASH';
    for (qw(start end)) {
        die "Invalid time\n" unless defined($c->{$_}) && $c->{$_} =~ /\A[0-9]{1,4}\z/ && $c->{$_} < 1440;
    }
    die "Choose different start and end times\n" if $c->{start} == $c->{end};
    die "Invalid work days\n" unless ref($c->{days}) eq 'ARRAY' && @{$c->{days}} &&
        @{$c->{days}} <= 7 && !grep { !defined || !/\A[1-7]\z/ } @{$c->{days}};
    my %seen;
    for my $group (qw(work personal always)) {
        die "Missing list\n" unless ref($c->{$group}) eq 'ARRAY';
        for my $host (@{$c->{$group}}) {
            die "Invalid website\n" unless defined($host) && length($host) <= 253 &&
                $host =~ /\A(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z][a-z0-9-]{0,61}[a-z0-9]\z/;
            die "Duplicate website\n" if $seen{$host}++;
        }
    }
    $config = $c;
}

sub domains {
    my ($group) = @_;
    my @out;
    for my $host (@{$config->{$group}}) {
        push @out, $host;
        push @out, "www.$host" if length($host) <= 249;
    }
    return @out;
}

sub profile {
    my ($minute, $hour, $weekday) = (localtime($_[0]))[1,2,6];
    my $minutes = 60 * $hour + $minute;
    my ($from, $to) = @{$config}{qw(start end)};
    my $overnight = $from > $to;
    # An overnight shift belongs to the day on which it began.
    $weekday = ($weekday + 6) % 7 if $overnight && $minutes < $to;
    my $working = $overnight ? ($minutes >= $from || $minutes < $to)
                             : ($minutes >= $from && $minutes < $to);
    return $working && (grep { $_ == ($weekday || 7) } @{$config->{days}}) ? 'work' : 'personal';
}

sub render {
    my ($original, $mode) = @_;
    my $text = $original;
    # Recognize only our own block. Reject broken or duplicate markers.
    if (index($text, $start) >= 0 || index($text, $end) >= 0) {
        $text =~ s/^\Q$start\E(?:^(?:0\.0\.0\.0|::)\t[a-z0-9.-]+\n)*^\Q$end\E//m
            or die "Unexpected contents in schedule section. No changes made.\n";
        die "Extra schedule markers. No changes made.\n"
            if index($text, $start) >= 0 || index($text, $end) >= 0;
    }
    return $text if $mode eq 'remove';
    die "Invalid schedule\n" unless $mode eq 'work' || $mode eq 'personal';
    die "Hosts file missing final newline\n" unless $text =~ /\n\z/;
    # Manage only our marked section, leaving independently created entries intact.
    my %added;
    my @names = grep { !$added{$_}++ } (domains('always'), domains($mode));
    return $text unless @names;
    $text .= $start;
    for my $name (@names) {
        for my $address ('0.0.0.0', '::') {
            $text .= "$address\t$name\n";
        }
    }
    return $text . $end;
}

sub snapshot {
    my ($path) = @_;
    sysopen(my $in, $path, O_RDONLY | O_NOFOLLOW) or die "Cannot open hosts file: $!";
    my @info = stat $in;
    die "Unexpected hosts file\n" unless -f $in && $info[3] == 1 && $info[4] == $> && $info[7] > 0;
    local $/;
    my $data = <$in>;
    die "Incomplete read\n" unless defined($data) && length($data) == $info[7];
    return $data;
}

sub update {
    my ($path, $mode) = @_;
    my $before = snapshot($path);
    my $after = render($before, $mode);
    return 0 if $after eq $before;

    # Copy the metadata, write in the same directory and replace atomically.
    my ($out, $tmp) = tempfile('.site-schedule.XXXXXXXX', DIR => dirname($path), UNLINK => 1);
    close $out or die "Cannot close temporary file: $!";
    system('/bin/cp', '-p', $path, $tmp) == 0 or die "Cannot preserve host file metadata\n";
    sysopen(my $writer, $tmp, O_WRONLY | O_TRUNC | O_NOFOLLOW) or die "Cannot write temporary file: $!";
    print {$writer} $after or die "Write failed: $!";
    close $writer or die "Cannot close temporary file: $!";
    die "Hosts changed during update. Will retry.\n" unless snapshot($path) eq $before;
    rename $tmp, $path or die "Cannot update hosts file: $!";
    return 1;
}

sub main {
    my $action = shift // 'check';
    my $mode = 'remove';
    if ($action ne 'remove') {
        die "Missing settings\n" unless exists $ENV{SITE_HOURS_CONFIG};
        configure($ENV{SITE_HOURS_CONFIG});
        $mode = profile(time);
    }
    return if $action eq 'check';
    die "Expected apply or remove\n" unless $action eq 'apply' || $action eq 'remove';
    die "Administrator access required\n" if $> != 0;
    $ENV{PATH} = '/usr/bin:/bin:/usr/sbin:/sbin';
    delete @ENV{qw(IFS CDPATH ENV BASH_ENV)};
    sysopen(my $lock, '/Library/Application Support/Site Hours/schedule.lock',
        O_WRONLY | O_CREAT | O_NOFOLLOW, 0600) or die "Cannot open schedule lock: $!";
    flock($lock, LOCK_EX) or die "Cannot lock schedule: $!";
    if (update($hosts, $action eq 'remove' ? 'remove' : $mode)) {
        system('/usr/bin/dscacheutil', '-flushcache');
        system('/usr/bin/killall', '-HUP', 'mDNSResponder');
    }
}
main(@ARGV) unless caller;
1;
