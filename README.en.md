# Silicon Capture

**Local photogrammetry for Apple Silicon Macs.** A native Swift 6 / SwiftUI application using Apple Object Capture (`RealityKit.PhotogrammetrySession`) to reconstruct objects from photographs.

[Русский](README.md) · [Architecture](ARCHITECTURE.md) · [Roadmap](ROADMAP.md) · [Validation results — Russian](Documentation/VALIDATION.md)

> **Status: early version 0.1.** The app builds and launches; image import, project persistence and image preparation have been checked. Successful reconstruction with a real photo dataset and the quality of USDZ/OBJ output remain unverified. This is the first development stage, not a finished mesh editor or print preparation tool.

## Features implemented

- Native three-column macOS interface with Russian and English localization.
- `.siliconcapture` project packages, copied photographs, metadata autosaving and reopening.
- Multiple-file/folder import, recursive discovery and drag and drop.
- Lazy thumbnails, sorting, basic camera EXIF and frame inclusion/exclusion.
- System-supported RAW decoding and separate 16-bit TIFF preparation; originals remain unchanged.
- Real Object Capture sessions: Preview, Reduced, Medium, Full and Raw, feature sensitivity, sample ordering, built-in object masking and bounding-box settings.
- RealityKit progress/stage events, cancellation and rejected-sample/error logging.
- USDZ viewing through SceneKit/Metal with orbit, zoom, pan, wireframe and reset.
- Native USDZ/OBJ requests; OBJ export preserves the complete materials/textures folder.
- CPU, Metal, memory, disk, thermal-state and Object Capture support diagnostics.

The app runs locally without cloud services, accounts, subscriptions or third-party dependencies. GitHub Actions checks source code only; user photographs are not uploaded to CI.

## Requirements

| Component | Requirement |
| --- | --- |
| OS | macOS 15 or later |
| Architecture | Apple Silicon / ARM64 |
| Reconstruction | `PhotogrammetrySession.isSupported == true` on the Mac |
| Build tools | Swift 6 and a macOS SDK from Xcode or compatible Command Line Tools |
| Storage | At least 5 GB before reconstruction; larger datasets need more |

Local validation used an Apple M2 with 8 CPU cores and 16 GB unified memory. The minimum macOS 15 deployment target has not been tested separately. Start with Preview or Reduced on a MacBook Air.

## Build and run

Clone this repository, enter its directory, then run:

```sh
Scripts/build.sh
open "build/Silicon Capture.app"
```

The script builds an ARM64 Release `.app` with a local ad-hoc signature. Build products are excluded from Git; `build/` is created during the build.

1. Create a `.siliconcapture` project.
2. Import photographs or folders. Copies are stored in the project.
3. Review the dataset and exclude individual frames through the context menu if needed.
4. Choose Preview or Reduced and start reconstruction.
5. Once reconstruction succeeds, inspect the model and export USDZ or the complete OBJ folder.

Follow the [real-photo integration scenario — Russian](Documentation/INTEGRATION_TEST.md). Synthetic test fixtures are not a reconstruction dataset. Absolute model scale is not calibrated.

## Development

```sh
Scripts/build.sh debug
Scripts/test.sh
"build/Silicon Capture.app/Contents/MacOS/SiliconCapture" --diagnostics
```

Tests generate temporary JPEG/TIFF fixtures and check project persistence, import, EXIF, orientation, thumbnails, original preservation, TIFF preparation without upscaling, path validation and export copying. They do not establish reconstruction quality.

`Scripts/swift-env.sh` supplies process-local library paths for CLT 6.4 quirks without modifying system files. Full Xcode is absent from the locally tested environment, so builds use Swift Package Manager.

### Xcode

Open `SiliconCapture.xcodeproj`, select **SiliconCapture** and an Apple Silicon Mac, or run:

```sh
xcodebuild -project SiliconCapture.xcodeproj -scheme SiliconCapture \
  -configuration Release -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/Xcode CODE_SIGNING_ALLOWED=NO build
```

This Xcode build has not yet been validated locally. The prepared [macOS CI workflow](.github/workflows/ci.yml) runs SwiftPM tests, packages the app and checks the Xcode project on an ARM64 runner. GitHub Actions has not run yet; that requires publishing the repository.

### Localization and packaging

The source of translations is [Localizable.xcstrings](SiliconCapture/Resources/Localizable.xcstrings). Xcode compiles it directly. Regenerate the checked-in CLT/SPM strings after editing it:

```sh
python3 Scripts/generate-localizations.py
Scripts/package-dmg.sh
hdiutil verify build/SiliconCapture-0.1-arm64.dmg
```

Python is only a localization export helper, not an application runtime dependency. A repeat DMG build needs a new filename, for example `Scripts/package-dmg.sh build/SiliconCapture-test.dmg`. Ad-hoc signing does not replace Developer ID signing or notarization.

## Structure

`SiliconCapture/App` contains the UI/state; `Core/Models` the data model; `Features` the gallery/viewer; `Services` reconstruction, images, storage and hardware monitoring; `Resources` localization. `Tests`, `Scripts` and `Documentation` contain checks, tooling and technical documentation.

Project packages contain `project.json`, `Images/`, `Masks/`, `Cache/`, `Checkpoints/`, `Models/`, `Exports/` and `Logs/`. Each run uses separate result/checkpoint folders. Checkpoint resume UI is not implemented yet.

## Roadmap and limitations

Quality analysis, Vision/manual masks, camera-specific RAW validation, resolution controls, checkpoint recovery, adaptive processing, measurements, mesh editing, scale calibration, print preparation and STL/3MF/PLY/glTF export remain planned. See the [roadmap](ROADMAP.md) and [current limitations — Russian](Documentation/API_LIMITATIONS.md).

See [CONTRIBUTING.md](CONTRIBUTING.md) for development and [CHANGELOG.md](CHANGELOG.md) for changes.

## License

This project is licensed under the **Mozilla Public License 2.0 (MPL-2.0)**. See [LICENSE](LICENSE) and [SOURCE_NOTICE.txt](SOURCE_NOTICE.txt).

When distributing a modified version, the MPL-covered source files, including changes to them, must be available to recipients under the license terms. Separate new files containing no MPL-covered code may use another license. Commercial use is permitted. See [Mozilla's FAQ](https://www.mozilla.org/en-US/MPL/2.0/FAQ/) for details.

Build scripts include the license and source notice in the `.app` and DMG. The project license does not set licensing terms for users' photographs or generated models.
