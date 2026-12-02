// swift-tools-version: 6.0
// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import PackageDescription
let package = Package(
    name: "SiliconCapture",
    defaultLocalization: "en",
    platforms: [.macOS(.v15)],
    products: [.executable(name: "SiliconCapture", targets: ["SiliconCapture"])],
    targets: [
        .executableTarget(name: "SiliconCapture", path: "SiliconCapture", exclude: ["Resources/Localizable.xcstrings"], resources: [.process("Resources")]),
        .testTarget(name: "SiliconCaptureTests", dependencies: ["SiliconCapture"], path: "Tests")
    ]
)
