#!/usr/bin/perl
# Makes en/index.html and en/android/index.html from index.html and android/index.html.
# Run after every change to those two pages:   perl tools/make-en.pl
# Only check that the English pages are up to date:   perl tools/make-en.pl --check
# Do not edit the two English pages by hand.
use strict; use warnings; use utf8;
use FindBin; chdir "$FindBin::Bin/.." or die $!;
binmode STDOUT, ':utf8';
my $check = grep { $_ eq '--check' } @ARGV;
my $site = 'https://jpemu-project.github.io';
my $stale = 0;

sub slurp { open my $f, '<:raw:utf8', $_[0] or return ''; local $/; my $t = <$f>; $t =~ s/\r\n/\n/g; $t }
sub must { my ($ok, $what) = @_; die "make-en: could not find: $what\n" unless $ok }

my %alt = (
  'theme-light' => 'Main window, Light Mode', 'theme-dark' => 'Main window, Dark Mode', 'theme-aqua' => 'Main window, Aqua Blue',
  'theme-metal' => 'Main window, Solid Metal', 'theme-bitterchoco' => 'Main window, Bitter Choco', 'theme-strawberrychoco' => 'Main window, Strawberry Choco',
  'theme-chinared' => 'Main window, China Red',
  'android-theme-light' => 'Main window, Light Mode', 'android-theme-dark' => 'Main window, Dark Mode', 'android-theme-aqua' => 'Main window, Aqua Blue',
  'android-theme-metal' => 'Main window, Solid Metal', 'android-theme-bitter' => 'Main window, Bitter Choco', 'android-theme-strawberry' => 'Main window, Strawberry Choco',
  'android-theme-china' => 'Main window, China Red',
);

sub head {
  my (%h) = @_;
  my $shot = $h{shot} ? qq(\n  "screenshot": "$site/img/$h{shot}",) : '';
  my $dl   = $h{dl}   ? qq(\n  "downloadUrl": "$h{dl}",) : '';
  return <<"HTML";
<!doctype html>
<!-- made by tools/make-en.pl from /$h{ja}index.html; do not edit by hand -->
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<meta name="description" content="$h{desc}">
<title>$h{title}</title>
<link rel="canonical" href="$site/en/$h{ja}">
<link rel="alternate" hreflang="ja" href="$site/$h{ja}">
<link rel="alternate" hreflang="en" href="$site/en/$h{ja}">
<link rel="alternate" hreflang="x-default" href="$site/$h{ja}">
<meta name="robots" content="index,follow">
<meta name="google-site-verification" content="zw16djGc47VGO-MvRD2EEUSGx_k5_EYi6Nx5ptHSYt4">
<meta property="og:type" content="website">
<meta property="og:site_name" content="JPEmu Renamer">
<meta property="og:title" content="$h{title}">
<meta property="og:description" content="$h{desc}">
<meta property="og:url" content="$site/en/$h{ja}">
<meta property="og:image" content="$site/img/$h{img}">
<meta property="og:image:width" content="1280">
<meta property="og:image:height" content="800">
<meta property="og:locale" content="en_US">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="$h{title}">
<meta name="twitter:description" content="$h{desc}">
<meta name="twitter:image" content="$site/img/$h{img}">
<script type="application/ld+json">
{
  "\@context": "https://schema.org",
  "\@type": "SoftwareApplication",
  "name": "$h{name}",
  "description": "$h{desc}",
  "url": "$site/en/$h{ja}",$dl
  "operatingSystem": "$h{os}",
  "applicationCategory": "$h{cat}",
  "image": "$site/img/$h{img}",$shot
  "isAccessibleForFree": true,
  "offers": {"\@type": "Offer", "price": "0", "priceCurrency": "USD"},
  "author": {"\@type": "Organization", "name": "JPEmu Project", "url": "https://github.com/jpemu-project"}
}
</script>
HTML
}

sub make {
  my ($src, $out, $ja, %h) = @_;
  my $t = slurp($src); must($t, $src);

  # number of systems, from the page's own text
  my ($n) = $t =~ $h{count}; must($n, "number of systems in $src");
  $h{desc} =~ s/\{n\}/$n/;

  # the Japanese head goes, the English one comes
  my $head = head(%h, ja => $ja);
  must($t =~ s/\A.*?(?=<link rel="icon")/$head/s, 'icon link');

  # Japanese text goes; choosing Japanese opens the Japanese page instead
  must($t =~ s/<span class="ja">.*?<\/span>//sg, 'Japanese text');
  must($t =~ s/data-lang="ja"(?=>)/data-lang="en"/, 'data-lang');
  $t =~ s/ data-ja="[^"]*" data-en="([^"]*)" placeholder="[^"]*" aria-label="[^"]*"/ data-en="$1" placeholder="$1" aria-label="$1"/g;

  # picture descriptions: the caption where there is one, otherwise the table above
  $t =~ s{alt="[^"]*"(></a><figcaption><span class="en">)([^<]*)(</span>)}{alt="$2"$1$2$3}g;
  $t =~ s{(<img src="[^"]*?img/((?:android-)?theme-\w+)\.jpg"[^>]*) alt="[^"]*"}{ '' . $1 . ' alt="' . ($alt{$2} // die "make-en: no alt for $2\n") . '"' }ge;

  # addresses: shared files from the top, pages to their English version
  $t =~ s{(href|src)="(?:\.\./)?(img/|dat/|mac/|lang\.js|comments\.js)}{$1="/$2}g;
  $t =~ s{href="(JPEmu-Android-[^"]+\.apk)"}{href="/android/$1"}g;
  $t =~ s{href="en/}{href="/en/}g;
  $t =~ s{'(guide|zh-hant/guide|zh-hans/guide|en/guide|releases|en/releases)/'}{'/$1/'}g;

  # the script: Japanese is another page, and a visit here must not change the saved language
  must($t =~ s{li\.querySelector\('\.ja'\)\.textContent}{''}, "script: li .ja");
  must($t =~ s{  setLang\(saved&&LANGS\.indexOf\(saved\)>=0\?saved:pick\(\)\);\n  sel\.addEventListener\('change',function\(\)\{setLang\(sel\.value\)\}\);}
{  var first=saved&&LANGS.indexOf(saved)>=0?saved:pick();
  setLang(first==='ja'?'en':first);
  if(first==='ja'){try{if(saved) localStorage.setItem('lang',saved); else localStorage.removeItem('lang')}catch(e){}}
  sel.addEventListener('change',function(){
    if(sel.value!=='ja') return setLang(sel.value);
    try{localStorage.setItem('lang','ja')}catch(e){}
    location.href='/$ja';
  });}, 'script: first language');

  # nothing Japanese may be left except the list of languages
  (my $rest = $t) =~ s/<(style|script)\b.*?<\/\1>//sg;
  $rest =~ s/<option[^>]*>.*?<\/option>|<dt>LANGUAGES<\/dt><dd>.*?<\/dd>|Language \/ 言語//sg;
  die "make-en: Japanese left in $out: $1\n" if $rest =~ /(.{0,60}[\x{3040}-\x{30ff}\x{4e00}-\x{9fff}].{0,60})/;

  if (slurp($out) eq $t) { print "$out: up to date\n"; return }
  if ($check) { print "$out: OUT OF DATE, run perl tools/make-en.pl\n"; $stale = 1; return }
  open my $f, '>:raw:utf8', $out or die $!; print $f $t; close $f;
  print "$out: written ($n systems)\n";
}

make('index.html', 'en/index.html', '',
  count => qr/Supports all (\d+) systems/,
  name  => 'JPEmu Renamer', os => 'Windows 10, Windows 11', cat => 'UtilitiesApplication', img => 'main.jpg', shot => 'rename.jpg',
  dl    => 'https://github.com/jpemu-project/JPEmu-Renamer/releases/latest/download/JPEmuRenamer-win-x64.zip',
  title => 'JPEmu Renamer: free emulator launcher and ROM renamer for Windows',
  desc  => 'Free, portable emulator launcher for Windows. Renames ROMs with No-Intro / OfflineList DATs by CRC32 and plays them with built-in libretro cores. {n} systems, 16 languages.');

make('android/index.html', 'en/android/index.html', 'android/',
  count => qr/Supported systems on Android \((\d+)\)/,
  name  => 'JPEmu for Android', os => 'Android', cat => 'GameApplication', img => 'android-main.jpg',
  title => 'JPEmu for Android: free emulator launcher with libretro cores',
  desc  => 'Free emulator launcher for Android 8.0 or later. Plays your own games with the same libretro cores as RetroArch, with on-screen buttons or a gamepad. {n} systems, 16 languages.');

exit $stale;
