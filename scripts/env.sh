# Sourced by the other scripts.
# Some Command Line Tools installs keep outdated *.private.swiftinterface files from an older
# version, which makes every Package.swift fail to link. If so, use a cleaned copy of those
# libraries inside .build (nothing on the system is changed).
PM="$(xcode-select -p)/usr/lib/swift/pm"
API="$PM/ManifestAPI/PackageDescription.swiftmodule"
if [ -n "$(find "$API" -name '*.private.swiftinterface' -mtime +300 2>/dev/null)" ]; then
    LIBS="$PWD/.build/swiftpm-libs"
    rm -rf "$LIBS"
    mkdir -p "$LIBS"
    cp -R "$PM/ManifestAPI" "$PM/PluginAPI" "$LIBS/"
    find "$LIBS" -name '*.private.swiftinterface' -delete
    export SWIFTPM_CUSTOM_LIBS_DIR="$LIBS"
fi
