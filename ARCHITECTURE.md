# Silicon Capture

Native Swift 6 / SwiftUI application, macOS 15+, arm64. No third-party dependencies or network access.

## Modules and data flow

`AppModel` (MainActor) owns presentation state and dispatches work to actors. `ProjectStorage` atomically persists JSON metadata inside `.siliconcapture` packages, manages immutable imported photo copies and unique reconstruction directories. `ImageProcessingService` enumerates supported files and uses ImageIO for metadata, Core Image for RAW conversion, and bounded ImageIO thumbnails. `PhotogrammetryService` owns exactly one RealityKit session and emits genuine events through an asynchronous callback. `HardwareMonitor` obtains public ProcessInfo, Metal and volume metrics.

Photographs → project copies → enabled-frame staging directory → PhotogrammetrySession → USDZ + native OBJ directory → viewer / export. Staging uses hard links where possible and copies otherwise. RAW and non-JPEG/PNG/HEIC inputs become TIFF in staging only; originals remain intact. Each run has its own checkpoint and result folders, avoiding stale checkpoints for a changed dataset.

The first viewer uses SceneKit's public USDZ loading and camera controls, backed by Metal. This supports rotation, zoom and pan with mouse/trackpad without implementing a custom renderer. Advanced rendering and mesh tools remain later stages. SceneKit is deprecated in newer SDKs but available on the macOS 15 deployment target; migration to a dedicated Metal renderer is planned for advanced mesh inspection.

A checked-in Xcode project and Swift package share source files. A local build script packages a directly runnable .app using SwiftPM and the installed command-line SDK, without requiring full Xcode. Ad-hoc signing is only for local use, not distribution/notarization.

## Environment inspected 2026-12-02

- macOS 27.2.1 (26B131), arm64, Swift 6.4.
- Active tools: /Library/Developer/CommandLineTools; full Xcode absent.
- xcodebuild unavailable. SDK contains RealityKit / RealityFoundation PhotogrammetrySession.
- Verified declarations: isSupported, modelFile(detail:geometry:), preview/reduced/medium/full/raw/custom, checkpointDirectory, object masking, featureSensitivity, sampleOrdering, requestProgressInfo, invalid/skipped samples.
- Runtime diagnostics confirmed Apple M2, 8 CPU cores, 16 GB unified memory, Metal Apple M2, Object Capture supported. Input limits reported: 1000 images, 16384 pixels.

## Sources

https://developer.apple.com/documentation/realitykit/photogrammetrysession
https://developer.apple.com/documentation/realitykit/creating-3d-objects-from-photographs
https://developer.apple.com/documentation/realitykit/photogrammetrysession/request

## Toolchain compatibility

CLT 6.4 framework rpaths omit SwiftPM build-service frameworks, the Testing framework and its interop dylib. `Scripts/swift-env.sh` supplies process-local search paths; `Scripts/test.sh` supplies the bundled TestingMacros plugin. The SDK also declares a newer State macro without its implementation plugin; a `ViewState<Value>` typealias explicitly selects SwiftUI's stable State property wrapper. No SDK or system files are modified.

## Validation

Debug and Release compile in Swift 6 mode for arm64/macOS 15. The locally signed .app launches; hardware diagnostics, native UI project creation and folder import have been exercised. Automated integration checks use generated JPEG/TIFF fixtures and do not test successful 3D reconstruction. See Documentation/VALIDATION.md for results.
