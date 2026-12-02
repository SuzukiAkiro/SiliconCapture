#!/bin/bash
# SPDX-License-Identifier: MPL-2.0
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

# CLT 6.4 ships SwiftPM frameworks without a working default rpath.
SC_TOOLCHAIN_ROOT="$(xcode-select -p)"
SC_PM_FRAMEWORKS="$SC_TOOLCHAIN_ROOT/usr/lib/swift/pm"
if [[ -d "$SC_PM_FRAMEWORKS/BuildServerProtocol.framework" ]]; then
    export DYLD_FRAMEWORK_PATH="$SC_TOOLCHAIN_ROOT/Library/Developer/Frameworks:$SC_PM_FRAMEWORKS:$SC_PM_FRAMEWORKS/SwiftBuild.framework/Versions/A/PlugIns/SWBBuildService.bundle/Contents/Frameworks${DYLD_FRAMEWORK_PATH:+:$DYLD_FRAMEWORK_PATH}"
fi

if [[ -f "$SC_TOOLCHAIN_ROOT/Library/Developer/usr/lib/lib_TestingInterop.dylib" ]]; then
    export DYLD_LIBRARY_PATH="$SC_TOOLCHAIN_ROOT/Library/Developer/usr/lib${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}"
fi
