#!/bin/bash
# SPDX-License-Identifier: MPL-2.0
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

set -euo pipefail
cd "$(dirname "$0")/.."
source Scripts/swift-env.sh
if [[ -f "$SC_TOOLCHAIN_ROOT/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib" ]]; then
    swift test --arch arm64 -Xswiftc -load-plugin-library -Xswiftc "$SC_TOOLCHAIN_ROOT/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"
else
    swift test --arch arm64
fi
