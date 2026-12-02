#!/bin/sh
# Builds the app as it goes to everyone (no server built in) and uploads it to App Store
# Connect, where it shows up in TestFlight after processing. Needs Xcode signed in to the
# team's account and the app to exist in App Store Connect.
#
#     Scripts/testflight.sh
set -eu
cd "$(dirname "$0")/.."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Every upload needs a higher build number; the time gives one without keeping count.
build=$(date -u +%Y%m%d%H%M)

xcodegen generate >/dev/null
xcodebuild -project Organizer.xcodeproj -scheme Organizer -configuration Release \
    -destination 'generic/platform=iOS' -derivedDataPath build/dd \
    -archivePath "$work/Putaway.xcarchive" -allowProvisioningUpdates \
    CURRENT_PROJECT_VERSION="$build" BACKEND_URL= archive | grep -E "error|ARCHIVE" || true
[ -d "$work/Putaway.xcarchive" ] || { echo "The archive was not built." >&2; exit 1; }

team=$(sed -n 's/^DEVELOPMENT_TEAM = //p' Config/Shared.xcconfig)
cat > "$work/export.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key>
	<string>app-store-connect</string>
	<key>destination</key>
	<string>upload</string>
	<key>signingStyle</key>
	<string>automatic</string>
	<key>teamID</key>
	<string>$team</string>
</dict>
</plist>
PLIST

xcodebuild -exportArchive -archivePath "$work/Putaway.xcarchive" -exportPath "$work/out" \
    -exportOptionsPlist "$work/export.plist" -allowProvisioningUpdates 2>&1 \
    | grep -E "error:|Error|EXPORT|Upload succeeded|is processing" || true
echo "Build $build of version $(sed -n 's/^MARKETING_VERSION = //p' Config/Shared.xcconfig)"
