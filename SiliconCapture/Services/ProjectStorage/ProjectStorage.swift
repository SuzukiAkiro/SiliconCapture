// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation

actor ProjectStorage {
    static let folders = ["Images", "Masks", "Cache", "Checkpoints", "Models", "Exports", "Logs"]
    private let fm = FileManager.default

    func create(at root: URL, name: String) throws -> CaptureProject {
        guard !fm.fileExists(atPath: root.path) else {
            throw CaptureError.message("A file or project already exists at this location.")
        }
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        for folder in Self.folders {
            try fm.createDirectory(at: root.appendingPathComponent(folder), withIntermediateDirectories: true)
        }
        let project = CaptureProject(name: name)
        try save(project, at: root)
        return project
    }

    func save(_ project: CaptureProject, at root: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(project).write(to: root.appendingPathComponent("project.json"), options: .atomic)
    }

    func open(_ root: URL) throws -> CaptureProject {
        let project = try JSONDecoder().decode(CaptureProject.self, from: Data(contentsOf: root.appendingPathComponent("project.json")))
        guard project.version == 1 else { throw CaptureError.message("Unsupported project version.") }
        for photo in project.photos { _ = try projectURL(root, photo.relativePath) }
        for result in project.results {
            if let path = result.usdzPath { _ = try projectURL(root, path) }
            if let path = result.objPath { _ = try projectURL(root, path) }
        }
        return project
    }

    func export(from source: URL, to destination: URL) throws {
        guard !fm.fileExists(atPath: destination.path) else {
            throw CaptureError.message("Choose a new export name; existing files are preserved.")
        }
        try fm.copyItem(at: source, to: destination)
    }

    func appendLog(_ text: String, root: URL) {
        let url = root.appendingPathComponent("Logs/operations.log")
        let line = Data("\(Date().ISO8601Format()) \(text)\n".utf8)
        if !fm.fileExists(atPath: url.path) { fm.createFile(atPath: url.path, contents: nil) }
        do {
            let handle = try FileHandle(forWritingTo: url)
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: line)
        } catch { /* UI retains the same message if disk logging fails. */ }
    }
}
