// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import AppKit
import SwiftUI
import Observation
import UniformTypeIdentifiers

extension UTType {
    static let siliconCaptureProject = UTType(exportedAs: "local.siliconcapture.project", conformingTo: .package)
}

@MainActor @Observable
final class AppModel {
    var project: CaptureProject?
    var root: URL?
    var selectedPhoto: UUID?
    var selectedResult: UUID?
    var section = "photos"
    var options = ReconstructionOptions()
    var isBusy = false
    var isReconstructing = false
    var progress: Double?
    var status = "Ready"
    var remaining: TimeInterval?
    var started: Date?
    var logs: [String] = []
    var errorMessage: String?
    var hardware: HardwareSnapshot?
    var sortByDate = false
    var showLog = false
    var showPerformance = false
    private var work: Task<Void, Never>?
    private var pendingSaves = 0
    var hasPendingWork: Bool { isBusy || pendingSaves > 0 }
    let images = ImageProcessingService()
    let storage = ProjectStorage()
    let photogrammetry = PhotogrammetryService()
    let monitor = HardwareMonitor()

    var enabledPhotos: [Photo] { sortedPhotos.filter(\.enabled) }
    var sortedPhotos: [Photo] {
        (project?.photos ?? []).sorted {
            if sortByDate, $0.capturedAt != $1.capturedAt { return $0.capturedAt < $1.capturedAt }
            return $0.originalName.localizedStandardCompare($1.originalName) == .orderedAscending
        }
    }
    var currentPhoto: Photo? { project?.photos.first { $0.id == selectedPhoto } }
    var currentResult: Reconstruction? { project?.results.first { $0.id == selectedResult } ?? project?.results.last }
    var modelURL: URL? {
        guard let root, let path = currentResult?.usdzPath else { return nil }
        return try? projectURL(root, path)
    }
    var canReconstruct: Bool { !isBusy && enabledPhotos.count >= 3 && hardware?.objectCaptureSupported == true }

    func log(_ message: String) {
        logs.append(message)
        if logs.count > 500 { logs.removeFirst(logs.count - 500) }
        if let root { Task { await storage.appendLog(message, root: root) } }
    }
    func fail(_ error: Error) {
        errorMessage = error.localizedDescription
        log(error.localizedDescription)
    }
    func refreshHardware() async {
        hardware = await monitor.snapshot(at: root ?? FileManager.default.homeDirectoryForCurrentUser)
    }
    func newProject() {
        guard !isBusy else { return }
        let panel = NSSavePanel()
        panel.title = String(localized: "New project")
        panel.allowedContentTypes = [.siliconCaptureProject]
        panel.nameFieldStringValue = "Untitled.siliconcapture"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        isBusy = true
        Task {
            defer { isBusy = false }
            do {
                let created = try await storage.create(at: url, name: url.deletingPathExtension().lastPathComponent)
                install(created, at: url)
            } catch { fail(error) }
        }
    }
    func openProject() {
        guard !isBusy else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.siliconCaptureProject]
        panel.canChooseDirectories = true
        panel.treatsFilePackagesAsDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        open(url)
    }
    func open(_ url: URL) {
        guard !isBusy else { return }
        isBusy = true
        Task {
            defer { isBusy = false }
            do { install(try await storage.open(url), at: url) }
            catch { fail(error) }
        }
    }
    private func install(_ project: CaptureProject, at url: URL) {
        self.project = project
        root = url
        section = "photos"
        selectedPhoto = nil
        selectedResult = project.results.last?.id
        logs = []
        status = "Ready"
        progress = nil
        NSDocumentController.shared.noteNewRecentDocumentURL(url)
        log("Opened project: \(project.name)")
    }
    func importDialog() {
        guard root != nil, !isBusy else { return }
        let panel = NSOpenPanel()
        panel.title = String(localized: "Import photographs")
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        importPhotos(panel.urls)
    }
    func importPhotos(_ urls: [URL]) {
        guard let root, !isBusy else { return }
        isBusy = true
        status = "Importing photographs"
        work = Task {
            defer { isBusy = false; work = nil; status = "Ready" }
            do {
                let report = try await images.importPhotos(urls, into: root)
                project?.photos.append(contentsOf: report.photos)
                try await save()
                log("Imported \(report.photos.count) photographs")
                for failure in report.failures { log(failure) }
                if !report.failures.isEmpty {
                    errorMessage = report.failures.prefix(15).joined(separator: "\n")
                    if report.failures.count > 15 { errorMessage! += "\n… \(report.failures.count - 15) more errors; see the log." }
                }
            } catch { fail(error) }
        }
    }
    func setEnabled(_ id: UUID, enabled: Bool) {
        guard !isBusy, let index = project?.photos.firstIndex(where: { $0.id == id }) else { return }
        project?.photos[index].enabled = enabled
        guard let snapshot = project, let capturedRoot = root else { return }
        pendingSaves += 1
        Task {
            defer { pendingSaves -= 1 }
            do { try await storage.save(snapshot, at: capturedRoot) } catch { fail(error) }
        }
    }
    func save() async throws {
        guard let project, let root else { return }
        try await storage.save(project, at: root)
    }
    func startReconstruction() {
        guard let root, canReconstruct else { return }
        let photos = enabledPhotos
        let options = options
        let runID = UUID()
        isBusy = true
        isReconstructing = true
        progress = nil
        remaining = nil
        started = Date()
        status = "Preparing photographs"
        work = Task {
            defer { isBusy = false; isReconstructing = false; work = nil; remaining = nil; started = nil }
            var result = Reconstruction(id: runID, date: Date(), detail: options.detail.rawValue)
            do {
                await refreshHardware()
                if let free = hardware?.freeDiskBytes, free < 5_000_000_000 {
                    throw CaptureError.message("At least 5 GB of free disk space is required. Large projects may need substantially more.")
                }
                if let limit = hardware?.maximumImages, photos.count > limit {
                    throw CaptureError.message("This Mac supports at most \(limit) images in a session.")
                }
                let input = try await images.prepare(photos, root: root, runID: runID) { [weak self] done, total in
                    await self?.preparationProgress(done, total)
                }
                try Task.checkCancellation()
                status = "Starting Object Capture"
                log("Object Capture: \(photos.count) images, \(options.detail.rawValue). Originals preserved; compatible copies prepared separately.")
                // Stable mapping of input file names back to photographs for rejected-sample diagnosis.
                let map = photos.enumerated().map { "\(String(format: "%06d", $0.offset)): \($0.element.originalName)" }.joined(separator: "\n")
                await storage.appendLog("Input map:\n" + map, root: root)
                try await photogrammetry.reconstruct(input: input, root: root, runID: runID, options: options) { [weak self] event in
                    await self?.receive(event)
                }
                result.usdzPath = "Models/\(runID.uuidString)/model.usdz"
                if options.includeOBJ { result.objPath = "Models/\(runID.uuidString)/OBJ" }
                project?.results.append(result)
                selectedResult = runID
                try await save()
                section = "models"
                progress = 1
                status = "Reconstruction complete"
                log(status)
            } catch is CancellationError {
                status = "Cancelled"
                progress = nil
                log(status)
            } catch {
                status = "Reconstruction failed"
                progress = nil
                fail(error)
            }
            // Checkpoints and any completed outputs stay on disk; only disposable staging is removed.
            do { try await images.removeStaging(root: root, runID: runID) } catch { log(error.localizedDescription) }
        }
    }
    private func preparationProgress(_ done: Int, _ total: Int) {
        status = "Preparing photographs: \(done)/\(total)"
    }
    private func receive(_ event: CaptureEvent) {
        switch event {
        case .progress(let value): progress = value
        case .status(let message): status = message; log(message)
        case .remaining(let time): remaining = time
        case .result(let url): log("Created: \(url.lastPathComponent)")
        case .rejected(let id, let reason): log("Object Capture sample \(id): \(reason). See input map in Logs/operations.log.")
        }
    }
    func cancel() {
        work?.cancel()
        Task { await photogrammetry.cancel() }
        status = "Cancelling"
    }
    func exportModel(obj: Bool) {
        guard !isBusy, let root, let result = currentResult,
              let path = obj ? result.objPath : result.usdzPath,
              let source = try? projectURL(root, path) else { return }
        let panel = NSSavePanel()
        panel.title = obj ? "Export OBJ folder with textures" : "Export USDZ"
        panel.nameFieldStringValue = obj ? "\(project?.name ?? "Model")-OBJ" : "\(project?.name ?? "Model").usdz"
        if !obj { panel.allowedContentTypes = [.usdz] }
        guard panel.runModal() == .OK, let destination = panel.url else { return }
        isBusy = true
        Task {
            defer { isBusy = false }
            do { try await storage.export(from: source, to: destination); log("Exported to \(destination.path)") }
            catch { fail(error) }
        }
    }
    func exportDiagnostics() {
        guard let hardware else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "SiliconCapture-diagnostics.txt"
        panel.allowedContentTypes = [.plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try hardware.report.write(to: url, atomically: true, encoding: .utf8) } catch { fail(error) }
    }
}
