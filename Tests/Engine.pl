use strict;
use warnings;
use POSIX qw(tzset);
use JSON::PP qw(encode_json decode_json);
use Time::Local qw(timelocal);
use File::Temp qw(tempfile);
use Test::More;
require './Engine/schedule.pl';
$ENV{TZ}='UTC';
$ENV{PATH}='/usr/bin:/bin:/usr/sbin:/sbin';
tzset();
configure($ENV{SITE_HOURS_CONFIG});
my $mon = timelocal(0,0,0,1,0,2024);
my $errors = 0;
for my $i (0..10079) {
    my $m = $i % 1440;
    my $want = $i < 5*1440 && $m>=540 && $m<1020 ? 'work' : 'personal';
    $errors++ if profile($mon+$i*60) ne $want;
}
is($errors,0,'whole week matches the app');
my ($file,$path)=tempfile(DIR=>'/private/tmp',UNLINK=>1);
my $before="127.0.0.1 localhost\n# independent settings\n0.0.0.0 local.example.org\n";
print $file $before;
close $file or die;
ok(update($path,'work'), 'apply schedule');
like(snapshot($path), qr/^::\twww\.news\.example\.org$/m, 'www and IPv6');
ok(!update($path,'work'), 'unchanged rules skip writes');
ok(update($path,'personal'), 'switch lists');
unlike(snapshot($path), qr/news\.example\.org/,'release work sites');
like(snapshot($path),qr/games\.example\.org/,'keep permanent sites');
ok(update($path,'remove'), 'remove schedule');
is(snapshot($path),$before,'original contents restored');
my $sample=decode_json($ENV{SITE_HOURS_CONFIG});
configure(encode_json({%$sample, start=>1320,end=>360,days=>[7]}));
is(profile($mon),'work', 'Sunday night into Monday');
is(profile($mon+21600),'personal', 'end of overnight shift');
for my $bad ('{}', encode_json({%$sample, work=>["site.example.com\nother.example.org"]})) {
    eval { configure($bad) };
    ok($@,'reject invalid settings');
}
done_testing();
