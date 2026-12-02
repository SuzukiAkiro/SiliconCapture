// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

// Disambiguate the long-standing property wrapper from the new State macro.
// The macOS 27 CLT SDK advertises that macro without shipping SwiftUIMacros.
typealias ViewState<Value> = SwiftUI.State<Value>
