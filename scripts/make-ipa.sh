#!/bin/bash
#
# Build an unsigned .ipa for Sideloadly.
#
# Run this on a Mac with Xcode 15 or later (iOS 17 SDK):
#
#     ./scripts/make-ipa.sh        # build + tests + .ipa
#     ./scripts/make-ipa.sh --no-tests
#
# The archive is made with code signing switched off, so nothing here needs a
# development team. Sideloadly signs the app with Lucas's own Apple ID.
#
set -euo pipefail

cd "$(dirname "$0")/.."

RUN_TESTS=1
for arg in "$@"; do
    case "$arg" in
        --no-tests) RUN_TESTS=0 ;;
        *)
            echo "Unknown option: $arg"
            exit 2
            ;;
    esac
done

if ! xcodebuild -version >/dev/null 2>&1; then
    echo "Xcode is not available on this Mac."
    echo "  xcode-select -p currently points at: $(xcode-select -p 2>/dev/null || echo 'nothing')"
    echo "Install Xcode from the App Store, open it once, then run:"
    echo "  sudo xcode-select -s /Applications/Xcode.app/Contents/Developer"
    exit 1
fi

echo "== Xcode =="
xcodebuild -version

PROJECT="iPhoneOrganiser/iPhoneOrganiser.xcodeproj"
SCHEME="iPhoneOrganiser"
BUILD_DIR="build"
ARCHIVE="$BUILD_DIR/iPhoneOrganiser.xcarchive"
APP="$ARCHIVE/Products/Applications/iPhoneOrganiser.app"
IPA="$BUILD_DIR/iPhoneOrganiser.ipa"

mkdir -p "$BUILD_DIR"
rm -rf "$ARCHIVE" "$BUILD_DIR/Payload" "$IPA"

if [ "$RUN_TESTS" -eq 1 ]; then
    echo "== Tests =="
    DEVICE_ID=$(xcrun simctl list devices available | grep -m1 -E "iPhone 1[5-9]" | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/' || true)
    if [ -z "${DEVICE_ID:-}" ]; then
        echo "No iPhone simulator found. Skipping tests (the app still builds)."
    else
        xcodebuild test \
            -project "$PROJECT" \
            -scheme "$SCHEME" \
            -destination "id=$DEVICE_ID" \
            CODE_SIGNING_ALLOWED=NO
    fi
fi

echo "== Archive (unsigned) =="
xcodebuild archive \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration Release \
    -destination "generic/platform=iOS" \
    -archivePath "$ARCHIVE" \
    CODE_SIGN_IDENTITY="" \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGN_ENTITLEMENTS="" \
    ENABLE_BITCODE=NO

if [ ! -d "$APP" ]; then
    echo "The archive did not contain an app bundle at $APP"
    exit 1
fi

echo "== Package =="
mkdir -p "$BUILD_DIR/Payload"
cp -R "$APP" "$BUILD_DIR/Payload/"
(cd "$BUILD_DIR" && zip -qry "iPhoneOrganiser.ipa" Payload)
rm -rf "$BUILD_DIR/Payload"

echo
echo "IPA: $(pwd)/$IPA"
ls -lh "$IPA"
shasum -a 256 "$IPA"
echo
echo "Install with Sideloadly: drag the .ipa in, choose your iPhone, enter your Apple ID."
