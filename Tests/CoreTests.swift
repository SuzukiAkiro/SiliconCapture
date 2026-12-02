// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
#if SWIFT_PACKAGE
import Testing
@testable import SiliconCapture
#endif

private func require(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
    if try !condition() { throw CaptureError.message("TEST FAILED: " + message) }
}

private func imageFixture(at url: URL, type: UTType = .jpeg) throws {
    let width = 64, height = 48
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    for i in stride(from: 0, to: pixels.count, by: 4) {
        pixels[i] = UInt8((i / 4) % 255)
        pixels[i + 1] = 128
        pixels[i + 2] = 64
        pixels[i + 3] = 255
    }
    let data = Data(pixels)
    let provider = CGDataProvider(data: data as CFData)!
    let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                        bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                        provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    let destination = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, [
        kCGImagePropertyOrientation: 6,
        kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFModel: "Test Camera"],
        kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: "2026:12:02 12:00:00"]
    ] as CFDictionary)
    try require(CGImageDestinationFinalize(destination), "write fixture")
}

private func runCoreChecks() async throws {
    let fm = FileManager.default
    let temp = fm.temporaryDirectory.appendingPathComponent("SiliconCaptureTests-\(UUID().uuidString)")
    try fm.createDirectory(at: temp, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: temp) }
    let storage = ProjectStorage()
    let service = ImageProcessingService()
    let root = temp.appendingPathComponent("Test.siliconcapture")
    var project = try await storage.create(at: root, name: "Round trip")
    for folder in ProjectStorage.folders { try require(fm.fileExists(atPath: root.appendingPathComponent(folder).path), "package folder \(folder)") }
    do { _ = try await storage.create(at: root, name: "Overwrite"); throw CaptureError.message("Overwrote project") }
    catch CaptureError.message(let message) { try require(message != "Overwrote project", "preserve existing project") }
    let input = temp.appendingPathComponent("Input/Nested")
    try fm.createDirectory(at: input, withIntermediateDirectories: true)
    let jpg = input.appendingPathComponent("camera.JPG")
    let tiff = input.appendingPathComponent("camera.tiff")
    try imageFixture(at: jpg)
    try imageFixture(at: tiff, type: .tiff)
    try Data("damaged".utf8).write(to: input.appendingPathComponent("broken.jpg"))
    try Data("ignore".utf8).write(to: input.appendingPathComponent("notes.txt"))
    // Optional fixtures for an actual UI import smoke test, never a reconstruction dataset.
    if let output = ProcessInfo.processInfo.environment["SC_WRITE_UI_FIXTURES"] {
        let destination = URL(fileURLWithPath: output)
        try fm.copyItem(at: input, to: destination)
    }
    let original = try Data(contentsOf: jpg)
    let report = try await service.importPhotos([temp.appendingPathComponent("Input")], into: root)
    try require(report.photos.count == 2, "recursive image import")
    try require(report.failures.count == 1, "damaged image is reported")
    try require(report.photos.allSatisfy { $0.width == 64 && $0.height == 48 }, "pixel metadata")
    try require(report.photos.allSatisfy { $0.camera == "Test Camera" }, "camera metadata")
    project.photos = report.photos
    project.photos[0].enabled = false
    try await storage.save(project, at: root)
    let reopened = try await storage.open(root)
    try require(reopened.photos == project.photos, "save/open round trip and exclusions")
    try require(reopened.id == project.id, "project identity")
    try require(try Data(contentsOf: jpg) == original, "original bytes preserved")
    for photo in report.photos {
        let copy = try projectURL(root, photo.relativePath)
        try require(fm.fileExists(atPath: copy.path), "photo copy exists")
        let thumbnail = await service.thumbnail(photo, root: root)
        try require(thumbnail != nil, "thumbnail decoding")
        let source = CGImageSourceCreateWithData(thumbnail! as CFData, nil)!
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)! as NSDictionary
        try require((props[kCGImagePropertyPixelWidth] as? Int ?? 0) <= 360, "bounded thumbnail")
    }
    let runID = UUID()
    let prepared = try await service.prepare(report.photos, root: root, runID: runID) { _, _ in }
    let preparedFiles = try fm.contentsOfDirectory(at: prepared, includingPropertiesForKeys: nil)
    try require(preparedFiles.count == 2, "enabled staging count")
    let stagedJPEG = preparedFiles.first { $0.pathExtension == "jpg" }!
    try require(try Data(contentsOf: stagedJPEG) == original, "JPEG staging preserves EXIF and bytes")
    let stagedTIFF = preparedFiles.first { $0.pathExtension == "tiff" }!
    let tiffSource = CGImageSourceCreateWithURL(stagedTIFF as CFURL, nil)!
    let tiffProps = CGImageSourceCopyPropertiesAtIndex(tiffSource, 0, nil)! as NSDictionary
    let stagedW = tiffProps[kCGImagePropertyPixelWidth] as? Int ?? 0
    let stagedH = tiffProps[kCGImagePropertyPixelHeight] as? Int ?? 0
    try require(stagedW * stagedH == 64 * 48, "no upscaling during conversion")
    try require(stagedW == 48 && stagedH == 64, "TIFF pixels honor EXIF orientation")
    try require(tiffProps[kCGImagePropertyOrientation] as? Int == 1, "normalized TIFF orientation")
    let stagedMetadata = tiffProps[kCGImagePropertyTIFFDictionary] as? NSDictionary
    try require(stagedMetadata?[kCGImagePropertyTIFFModel] as? String == "Test Camera", "TIFF retains camera metadata")
    try await service.removeStaging(root: root, runID: runID)
    try require(!fm.fileExists(atPath: prepared.path), "staging cleanup")
    try require(try Data(contentsOf: jpg) == original, "cleanup preserves original")
    for path in ["../escape", "/etc/passwd", "Images/../../escape"] {
        var rejected = false
        do { _ = try projectURL(root, path) } catch { rejected = true }
        try require(rejected, "reject path traversal: \(path)")
    }
    try fm.createSymbolicLink(at: root.appendingPathComponent("Images/escape"), withDestinationURL: temp)
    var rejectedLink = false
    do { _ = try projectURL(root, "Images/escape/file.jpg") } catch { rejectedLink = true }
    try require(rejectedLink, "reject escaping symlink")
    let export = temp.appendingPathComponent("export.jpg")
    try await storage.export(from: jpg, to: export)
    try require(try Data(contentsOf: export) == original, "export copies exact bytes")
    var rejectedOverwrite = false
    do { try await storage.export(from: jpg, to: export) } catch { rejectedOverwrite = true }
    try require(rejectedOverwrite, "export never silently overwrites")
    let objSource = temp.appendingPathComponent("NativeOBJ")
    try fm.createDirectory(at: objSource, withIntermediateDirectories: true)
    let objFiles = ["model.obj": Data("mtllib model.mtl\nv 0 0 0\n".utf8),
                    "model.mtl": Data("map_Kd texture.jpg\n".utf8), "texture.jpg": original]
    for (name, data) in objFiles { try data.write(to: objSource.appendingPathComponent(name)) }
    let objExport = temp.appendingPathComponent("ExportOBJ")
    try await storage.export(from: objSource, to: objExport)
    for (name, data) in objFiles {
        try require(try Data(contentsOf: objExport.appendingPathComponent(name)) == data, "OBJ bundle export preserves \(name)")
    }
    var future = project
    future.version = 100
    try await storage.save(future, at: root)
    var rejectedVersion = false
    do { _ = try await storage.open(root) } catch { rejectedVersion = true }
    try require(rejectedVersion, "reject incompatible project version")
    let hardware = await HardwareMonitor().snapshot(at: temp)
    try require(hardware.cores > 0 && hardware.memoryBytes > 0, "real hardware metrics")
    print("PASS: project round trip, recursive import, EXIF, damaged images, original preservation, thumbnails, conversion, cleanup, path validation, export and hardware")
}

#if SWIFT_PACKAGE
@Test func coreIntegrationChecks() async throws { try await runCoreChecks() }
#else
@main enum CoreTestRunner {
    static func main() async throws { try await runCoreChecks() }
}
#endif
