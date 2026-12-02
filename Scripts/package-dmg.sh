#!/bin/bash
# SPDX-License-Identifier: MPL-2.0
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ! -d "build/Silicon Capture.app" ]]; then
    echo 'Build the app with Scripts/build.sh first.' >&2
    exit 1
fi
SC_DMG_STAGE="$(mktemp -d "$PWD/build/.dmg.XXXXXX")"
trap 'if [[ -d "$SC_DMG_STAGE" ]]; then /bin/rm -r -- "$SC_DMG_STAGE"; fi' EXIT
ditto "build/Silicon Capture.app" "$SC_DMG_STAGE/Silicon Capture.app"
ln -s /Applications "$SC_DMG_STAGE/Applications"
cp LICENSE SOURCE_NOTICE.txt "$SC_DMG_STAGE/"
# Refuse to overwrite any existing image. A repeat build may specify a new output path.
output="${1:-$PWD/build/SiliconCapture-0.1-arm64.dmg}"
if [[ -e "$output" ]]; then
    echo "Image already exists; choose a different output path: $output" >&2
    exit 1
fi
hdiutil create -volname 'Silicon Capture' -srcfolder "$SC_DMG_STAGE" -format UDZO "$output"
