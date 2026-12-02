// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation
import ImageIO
import CoreImage
import UniformTypeIdentifiers

struct ImportReport: Sendable {
    var photos: [Photo] = []
    var failures: [String] = []
}

actor ImageProcessingService {
    private let context = CIContext(options: [.cacheIntermediates: false])
    private var thumbnails: [UUID: Data] = [:]
    private var thumbnailOrder: [UUID] = []
    private let thumbnailLimit = 96

    func discover(_ selections: [URL]) -> [URL] {
        let fm = FileManager.default
        var files: [URL] = []
        for selection in selections {
            var directory: ObjCBool = false
            guard fm.fileExists(atPath: selection.path, isDirectory: &directory) else { continue }
            if directory.boolValue {
                if let enumerator = fm.enumerator(at: selection, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles, .skipsPackageDescendants]) {
                    for case let file as URL in enumerator {
                        if (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true, accepts(file) { files.append(file) }
                    }
                }
            } else if accepts(selection) { files.append(selection) }
        }
        return Array(Set(files.map { $0.standardizedFileURL })).sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    private func accepts(_ file: URL) -> Bool {
        if let type = UTType(filenameExtension: file.pathExtension), type.conforms(to: .image) { return true }
        return ["cr2", "cr3", "nef", "arw", "raf", "dng", "heif"].contains(file.pathExtension.lowercased())
    }

    func importPhotos(_ selections: [URL], into root: URL) throws -> ImportReport {
        let scopes = selections.filter { $0.startAccessingSecurityScopedResource() }
        defer { scopes.forEach { $0.stopAccessingSecurityScopedResource() } }
        var report = ImportReport()
        for file in discover(selections) {
            try Task.checkCancellation()
            do {
                let photo: Photo = try autoreleasepool {
                    guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
                          let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any],
                          let width = properties[kCGImagePropertyPixelWidth as String] as? Int,
                          let height = properties[kCGImagePropertyPixelHeight as String] as? Int else {
                        throw CaptureError.message("Unsupported or damaged image")
                    }
                    let tiff = properties[kCGImagePropertyTIFFDictionary as String] as? [String: Any]
                    let exif = properties[kCGImagePropertyExifDictionary as String] as? [String: Any]
                    let id = UUID()
                    let relative = "Images/\(id.uuidString).\(file.pathExtension.lowercased())"
                    try FileManager.default.copyItem(at: file, to: projectURL(root, relative))
                    return Photo(id: id, relativePath: relative, originalName: file.lastPathComponent,
                                 width: width, height: height,
                                 camera: tiff?[kCGImagePropertyTIFFModel as String] as? String ?? "—",
                                 capturedAt: exif?[kCGImagePropertyExifDateTimeOriginal as String] as? String ?? "")
                }
                report.photos.append(photo)
            } catch { report.failures.append("\(file.lastPathComponent): \(error.localizedDescription)") }
        }
        return report
    }

    func thumbnail(_ photo: Photo, root: URL) -> Data? {
        if let cached = thumbnails[photo.id] { return cached }
        let data: Data? = autoreleasepool {
            guard let url = try? projectURL(root, photo.relativePath),
                  let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 360,
                    kCGImageSourceShouldCacheImmediately: true
                  ] as CFDictionary) else { return nil }
            let buffer = NSMutableData()
            guard let destination = CGImageDestinationCreateWithData(buffer, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
            CGImageDestinationAddImage(destination, image, nil)
            guard CGImageDestinationFinalize(destination) else { return nil }
            return buffer as Data
        }
        if let data {
            thumbnails[photo.id] = data
            thumbnailOrder.append(photo.id)
            if thumbnailOrder.count > thumbnailLimit { thumbnails.removeValue(forKey: thumbnailOrder.removeFirst()) }
        }
        return data
    }

    func prepare(_ photos: [Photo], root: URL, runID: UUID,
                 progress: @Sendable (Int, Int) async -> Void) async throws -> URL {
        let directory = root.appendingPathComponent("Cache/\(runID.uuidString)/Input")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for (index, photo) in photos.enumerated() {
            try Task.checkCancellation()
            try autoreleasepool {
                let source = try projectURL(root, photo.relativePath)
                let ext = source.pathExtension.lowercased()
                let basename = String(format: "%06d", index)
                if ["jpg", "jpeg", "png", "heic", "heif"].contains(ext) {
                    let target = directory.appendingPathComponent("\(basename).\(ext)")
                    do { try FileManager.default.linkItem(at: source, to: target) }
                    catch { try FileManager.default.copyItem(at: source, to: target) }
                } else {
                    // System RAW decoder; any failure is explicit. Never overwrite the original.
                    guard let image = CIImage(contentsOf: source, options: [.applyOrientationProperty: true]),
                          let space = CGColorSpace(name: CGColorSpace.sRGB) else {
                        throw CaptureError.message("Cannot decode \(photo.originalName) with the system RAW decoder.")
                    }
                    guard let rendered = context.createCGImage(image, from: image.extent,
                            format: .RGBA16, colorSpace: space),
                          let destination = CGImageDestinationCreateWithURL(
                            directory.appendingPathComponent("\(basename).tiff") as CFURL,
                            UTType.tiff.identifier as CFString, 1, nil) else {
                        throw CaptureError.message("Cannot prepare \(photo.originalName).")
                    }
                    var metadata: [String: Any] = [:]
                    if let imageSource = CGImageSourceCreateWithURL(source as CFURL, nil),
                       let properties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [String: Any] {
                        metadata = properties
                    }
                    // Pixels have already been oriented by Core Image.
                    metadata[kCGImagePropertyOrientation as String] = 1
                    metadata[kCGImagePropertyPixelWidth as String] = rendered.width
                    metadata[kCGImagePropertyPixelHeight as String] = rendered.height
                    CGImageDestinationAddImage(destination, rendered, metadata as CFDictionary)
                    guard CGImageDestinationFinalize(destination) else {
                        throw CaptureError.message("Cannot write prepared TIFF for \(photo.originalName).")
                    }
                    context.clearCaches()
                }
            }
            await progress(index + 1, photos.count)
        }
        return directory
    }

    func removeStaging(root: URL, runID: UUID) throws {
        let directory = root.appendingPathComponent("Cache/\(runID.uuidString)")
        if FileManager.default.fileExists(atPath: directory.path) { try FileManager.default.removeItem(at: directory) }
    }
}
