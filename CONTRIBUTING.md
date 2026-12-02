# Contributing to Silicon Capture

Silicon Capture is an early-stage native macOS project licensed under [MPL-2.0](LICENSE). Its current status is described in the [roadmap](ROADMAP.md), [architecture](ARCHITECTURE.md) and [validation report](Documentation/VALIDATION.md).

## Development setup

An Apple Silicon Mac, macOS 15+ and Swift 6 are required. Full Xcode provides Xcode-project validation and Instruments; compatible Command Line Tools can build the Swift package.

```sh
Scripts/build.sh debug
Scripts/test.sh
Scripts/build.sh
```

The Xcode build command is in the [README](README.en.md#xcode).

## Pull requests

A useful pull request describes the problem, resulting behavior and validation. Platform-specific changes benefit from macOS, Swift/Xcode and hardware details. Generated-fixture tests and reconstruction with real photographs are separate forms of validation.

Translations are maintained in `SiliconCapture/Resources/Localizable.xcstrings`. The command `python3 Scripts/generate-localizations.py` updates the checked-in CLT/SPM strings after translation changes.

Contributions use MPL-2.0. Existing source files demonstrate the SPDX identifier and standard license notice; license/source notices are also included in application packaging.

## Bug reports and feature requests

Issue templates collect reproduction steps, environment details and relevant reconstruction settings. Small generated fixtures are preferred for reproducible image-processing tests. Real-photo samples are optional and should be shared only when suitable for public redistribution.
