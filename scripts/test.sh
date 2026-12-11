#!/bin/sh
# With only the Command Line Tools installed, Swift Testing needs to be pointed at its framework.
set -e
cd "$(dirname "$0")/.."
. scripts/env.sh
DEV="$(xcode-select -p)"
if [ -d "$DEV/Library/Developer/Frameworks/Testing.framework" ]; then
    F="$DEV/Library/Developer/Frameworks"
    L="$DEV/Library/Developer/usr/lib"
    exec swift test -Xswiftc -plugin-path -Xswiftc "$DEV/usr/lib/swift/host/plugins/testing" \
        -Xswiftc -F -Xswiftc "$F" -Xlinker -F -Xlinker "$F" \
        -Xlinker -rpath -Xlinker "$F" -Xlinker -rpath -Xlinker "$L" "$@"
fi
exec swift test "$@"
