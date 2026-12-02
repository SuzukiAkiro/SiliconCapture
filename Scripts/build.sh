#!/bin/bash
# SPDX-License-Identifier: MPL-2.0
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

set -euo pipefail
cd "$(dirname "$0")/.."
source Scripts/swift-env.sh
configuration="${1:-release}"
if [[ "$configuration" != release && "$configuration" != debug ]]; then
    echo 'Usage: Scripts/build.sh [release|debug]' >&2
    exit 2
fi
swift build -c "$configuration" --arch arm64
binary_directory="$(swift build -c "$configuration" --arch arm64 --show-bin-path)"
mkdir -p build
SC_BUILD_STAGE="$(mktemp -d "$PWD/build/.package.XXXXXX")"
# This directory is created by this invocation and contains generated build files only.
trap 'if [[ -d "$SC_BUILD_STAGE" ]]; then /bin/rm -r -- "$SC_BUILD_STAGE"; fi' EXIT
app_directory="$SC_BUILD_STAGE/Silicon Capture.app"
mkdir -p "$app_directory/Contents/MacOS" "$app_directory/Contents/Resources"
cp "$binary_directory/SiliconCapture" "$app_directory/Contents/MacOS/SiliconCapture"
cp Documentation/Info.plist "$app_directory/Contents/Info.plist"
cp LICENSE SOURCE_NOTICE.txt "$app_directory/Contents/Resources/"
cp SiliconCapture/Resources/Credits.rtf "$app_directory/Contents/Resources/"
cp -R SiliconCapture/Resources/en.lproj "$app_directory/Contents/Resources/"
cp -R SiliconCapture/Resources/ru.lproj "$app_directory/Contents/Resources/"
for resource_bundle in "$binary_directory"/*.bundle; do
    [[ -d "$resource_bundle" ]] && cp -R "$resource_bundle" "$app_directory/Contents/Resources/"
done
codesign --force --sign - "$app_directory"
# Never truncate a running application's executable. Publish the completed new bundle.
if [[ -e "$PWD/build/Silicon Capture.app" ]]; then
    mv "$PWD/build/Silicon Capture.app" "$SC_BUILD_STAGE/previous.app"
fi
mv "$app_directory" "$PWD/build/Silicon Capture.app"
echo "Built: $PWD/build/Silicon Capture.app"
