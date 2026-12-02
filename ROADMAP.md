# Silicon Capture roadmap

## Current version — 0.1

The native macOS app includes copied-photo project packages, metadata autosaving, recursive import, thumbnails, basic EXIF, Object Capture configuration and event handling, a USDZ viewer, USDZ/OBJ export paths and hardware diagnostics. SwiftPM builds, generated-fixture tests, project/import UI smoke checks and local app/DMG packaging have passed on M2 / 16 GB.

Successful reconstruction and USDZ/OBJ quality remain unverified without a real photograph dataset. Full Xcode builds and the GitHub workflow have not run yet. Details: [validation](Documentation/VALIDATION.md) and [current limitations](Documentation/API_LIMITATIONS.md).

## Next validation milestones

- End-to-end reconstruction with real photographs and inspection of USDZ/OBJ geometry and textures.
- Canon EOS-1Ds Mark III CR2 and other camera-specific RAW tests.
- Xcode-project validation, minimum macOS 15 testing and Instruments profiling.
- Long-running reconstruction, cancellation and memory/storage stress tests.

## Professional photography

- Photo quality analysis and dataset recommendations.
- Resolution preparation controls and expanded lens/exposure EXIF.
- Vision object masks, imported masks and manual mask editing.

## Projects and performance

- Referenced images, security-scoped bookmarks and relinking.
- Checkpoint resume and crash recovery.
- Cache management, adaptive preprocessing and memory-pressure handling.
- Eco, Balanced and Performance modes for application-controlled processing.

## Geometry and print preparation

- Advanced viewport, point clouds, camera poses and measurements.
- Mesh editing with undo/redo and topology analysis.
- Scale calibration, orientation, dimensions and print preparation.
- STL, PLY, 3MF and glTF/GLB export with round-trip validation.

## Distribution

- Complete RU/EN localization and accessibility validation.
- Developer ID signing, notarization and clean-Mac installation checks.
- Versioned releases with validation results and checksums.
