#!/bin/zsh -f
set -euo pipefail
cd "${0:A:h}"
mkdir -p .build/cache
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
/usr/bin/xcrun swiftc -swift-version 5 -parse-as-library App/Schedule.swift Tests/Settings.swift -o .build/Settings
.build/Settings
/usr/bin/plutil -lint .build/test.plist
export SITE_HOURS_CONFIG=$(/usr/bin/plutil -extract EnvironmentVariables.SITE_HOURS_CONFIG raw -o - .build/test.plist)
/usr/bin/perl -T Engine/schedule.pl check
/usr/bin/perl -T Tests/Engine.pl
