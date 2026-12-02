#!/usr/bin/env python3
# SPDX-License-Identifier: MPL-2.0
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

"""Export the checked-in String Catalog for builds using Command Line Tools.
Full Xcode compiles the catalog directly; SwiftPM uses these generated strings.
"""
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
resources = root / 'SiliconCapture' / 'Resources'
catalog = json.loads((resources / 'Localizable.xcstrings').read_text())
for language in ('en', 'ru'):
    lines = ['/* SPDX-License-Identifier: MPL-2.0 */']
    for key, entry in sorted(catalog['strings'].items()):
        value = entry['localizations'][language]['stringUnit']['value']
        lines.append(json.dumps(key, ensure_ascii=False) + ' = ' + json.dumps(value, ensure_ascii=False) + ';')
    destination = resources / (language + '.lproj')
    destination.mkdir(exist_ok=True)
    (destination / 'Localizable.strings').write_text('\n'.join(lines) + '\n')
