// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation
import RealityKit

struct Photo: Codable, Identifiable, Sendable, Equatable {
    var id = UUID()
    var relativePath: String
    var originalName: String
    var width: Int
    var height: Int
    var camera: String
    var capturedAt: String
    var enabled = true
}

struct Reconstruction: Codable, Identifiable, Sendable {
    var id: UUID
    var date: Date
    var detail: String
    var usdzPath: String?
    var objPath: String?
}

struct CaptureProject: Codable, Sendable {
    var version = 1
    var id = UUID()
    var name: String
    var photos: [Photo] = []
    var results: [Reconstruction] = []
}

enum DetailLevel: String, CaseIterable, Codable, Identifiable, Sendable {
    case preview, reduced, medium, full, raw
    var id: String { rawValue }
    var value: PhotogrammetrySession.Request.Detail {
        switch self {
        case .preview: .preview
        case .reduced: .reduced
        case .medium: .medium
        case .full: .full
        case .raw: .raw
        }
    }
}

struct ReconstructionOptions: Sendable {
    var detail: DetailLevel = .reduced
    var highSensitivity = false
    var sequential = false
    var objectMasking = true
    var ignoreBoundingBox = false
    var includeOBJ = true
}

enum CaptureError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let text): text }
    }
}

/// Only permit relative paths contained in the package, including after resolving symlinks.
func projectURL(_ root: URL, _ relative: String) throws -> URL {
    let base = root.resolvingSymlinksInPath().standardizedFileURL
    let components = relative.split(separator: "/", omittingEmptySubsequences: false)
    guard !components.isEmpty else { throw CaptureError.message("Empty project path") }
    var candidate = base
    for component in components {
        guard !component.isEmpty, component != ".", component != ".." else {
            throw CaptureError.message("Invalid project path: \(relative)")
        }
        // Resolve each existing parent even when the final file does not exist yet.
        candidate = candidate.appendingPathComponent(String(component)).resolvingSymlinksInPath().standardizedFileURL
        guard candidate.path.hasPrefix(base.path + "/") else {
            throw CaptureError.message("Invalid project path: \(relative)")
        }
    }
    return candidate
}
