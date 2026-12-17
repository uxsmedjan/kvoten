#!/bin/zsh
# Tests the code and builds build/Kvotvakt.app, signed ad hoc for this Mac.
set -eu
cd -- "${0:A:h}"

app="build/Kvotvakt.app"
swift test
# SwiftPM records the deployment target as the SDK version. macOS needs the real one to apply its current design.
sdk=(-Xlinker -platform_version -Xlinker macos -Xlinker 14.0 -Xlinker "$(xcrun --sdk macosx --show-sdk-version)")
swift build -c release --product Kvotvakt $sdk
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path $sdk)/Kvotvakt" "$app/Contents/MacOS/"
plutil -lint Resources/Info.plist Resources/*.lproj/Localizable.strings
xcrun actool Resources/Kvotvakt.icon --compile "$app/Contents/Resources" --app-icon Kvotvakt \
    --platform macosx --minimum-deployment-target 14.0 --output-partial-info-plist build/icon.plist > /dev/null
cp Resources/Info.plist "$app/Contents/"
cp -R Resources/*.lproj "$app/Contents/Resources/"
codesign --force --sign - "$app"
codesign --verify --strict --deep "$app"
echo "Built $PWD/$app"
