# Changelog

## Unreleased — initial 0.1.0 implementation

### Added

- Native Swift 6 / SwiftUI macOS app for Apple Silicon.
- Project packages, metadata autosaving and copied-photo import.
- Recursive folder import, drag and drop, thumbnails, basic EXIF and frame inclusion controls.
- System RAW decoding and separate TIFF preparation without changing originals.
- RealityKit Object Capture service, configuration, genuine progress events, cancellation and diagnostics.
- USDZ viewer and native USDZ / OBJ request/export paths.
- Russian/English String Catalog, local build/test/DMG scripts and generated-fixture integration checks.
- Xcode project, Swift package and GitHub CI configuration.
- MPL-2.0 license, per-source notices and license/source information bundled in the app and DMG.

### Validation limits

- Debug/Release SwiftPM builds, fixture tests, project/import UI smoke checks and local app/DMG verification passed on M2 / 16 GB.
- Successful reconstruction, camera-specific RAW compatibility and the quality of USDZ/OBJ remain unverified without a real photo dataset.
- Full Xcode builds and the GitHub workflow have not run yet.
- Mesh editing, print preparation, calibrated scale and additional export codecs are planned.
- No release/tag has been published.
