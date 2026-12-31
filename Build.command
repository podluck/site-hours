#!/bin/zsh -f
# Run from a checkout on a Mac with recent Command Line Tools.
set -euo pipefail
cd "${0:A:h}"
out="$PWD/.build"
app="$out/Site Hours.app"
export CLANG_MODULE_CACHE_PATH="$out/cache"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$out/cache"
/usr/bin/plutil -lint App/Info.plist
/usr/bin/perl -T -c Engine/schedule.pl
/bin/zsh -fn Engine/admin.zsh
{
  print 'import Foundation'
  print 'enum Embedded {'
  for pair in admin:admin.zsh authorize:authorize.applescript engine:schedule.pl; do
    key=${pair%%:*}
    file=${pair#*:}
    data=$(/usr/bin/base64 -i "Engine/$file" | /usr/bin/tr -d '\n')
    print "static let $key = String(decoding: Data(base64Encoded: \"$data\")!, as: UTF8.self)"
  done
  print '}'
} > "$out/Embedded.swift"
for arch in arm64 x86_64; do
  /usr/bin/xcrun swiftc -O -whole-module-optimization -swift-version 5 -parse-as-library \
    -target "$arch-apple-macosx14.0" -module-name SiteHours -file-prefix-map "$PWD=." \
    App/*.swift .build/Embedded.swift -o "$out/SiteHours-$arch"
done
/usr/bin/xcrun lipo -create "$out/SiteHours-arm64" "$out/SiteHours-x86_64" -output "$app/Contents/MacOS/SiteHours"
/bin/cp LICENSE "$app/Contents/Resources/LICENSE.txt"
/bin/cp App/Info.plist "$app/Contents/Info.plist"
/usr/bin/xcrun swift Tools/Icon.swift "$out"
/usr/bin/iconutil -c icns "$out/SiteHours.iconset" -o "$app/Contents/Resources/SiteHours.icns"
/usr/bin/codesign --force --sign - --timestamp=none --identifier app.sitehours.editor "$app"
/usr/bin/codesign --verify --strict --all-architectures "$app"
/usr/bin/xcrun lipo -archs "$app/Contents/MacOS/SiteHours"
print 'Built .build/Site Hours.app'
