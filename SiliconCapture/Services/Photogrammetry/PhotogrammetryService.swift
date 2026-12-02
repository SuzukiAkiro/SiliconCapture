// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation
import RealityKit
import OSLog

enum CaptureEvent: Sendable {
    case progress(Double)
    case status(String)
    case remaining(TimeInterval?)
    case result(URL)
    case rejected(Int, String)
}

/// The session never leaves this actor. A second run cannot start until the first exits.
actor PhotogrammetryService {
    private var session: PhotogrammetrySession?
    private let logger = Logger(subsystem: "local.SiliconCapture", category: "Photogrammetry")

    func cancel() { session?.cancel() }

    func reconstruct(input: URL, root: URL, runID: UUID, options: ReconstructionOptions,
                     receive: @Sendable (CaptureEvent) async -> Void) async throws {
        guard session == nil else { throw CaptureError.message("A reconstruction is already running.") }
        guard PhotogrammetrySession.isSupported else { throw CaptureError.message("Object Capture is not supported on this Mac.") }
        try Task.checkCancellation()
        let output = root.appendingPathComponent("Models/\(runID.uuidString)")
        let checkpoints = root.appendingPathComponent("Checkpoints/\(runID.uuidString)")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: checkpoints, withIntermediateDirectories: true)
        var configuration = PhotogrammetrySession.Configuration()
        configuration.featureSensitivity = options.highSensitivity ? .high : .normal
        configuration.sampleOrdering = options.sequential ? .sequential : .unordered
        configuration.isObjectMaskingEnabled = options.objectMasking
        configuration.ignoreBoundingBox = options.ignoreBoundingBox
        configuration.checkpointDirectory = checkpoints
        let active = try PhotogrammetrySession(input: input, configuration: configuration)
        session = active
        defer { active.cancel(); session = nil }
        var requests: [PhotogrammetrySession.Request] = [
            .modelFile(url: output.appendingPathComponent("model.usdz"), detail: options.detail.value)
        ]
        if options.includeOBJ {
            // A directory URL is the native Object Capture OBJ output (including MTL/textures).
            let objDirectory = output.appendingPathComponent("OBJ", isDirectory: true)
            try FileManager.default.createDirectory(at: objDirectory, withIntermediateDirectories: true)
            requests.append(.modelFile(url: objDirectory, detail: options.detail.value))
        }
        let requestCount = requests.count
        var fractions: [PhotogrammetrySession.Request: Double] = [:]
        var completed = Set<PhotogrammetrySession.Request>()
        let outputs = active.outputs
        try active.process(requests: requests)
        logger.info("Started real reconstruction: \(runID.uuidString, privacy: .public)")
        for try await event in outputs {
            if Task.isCancelled { active.cancel(); throw CancellationError() }
            switch event {
            case .requestProgress(let request, let fraction):
                fractions[request] = fraction
                await receive(.progress(fractions.values.reduce(0, +) / Double(requestCount)))
            case .requestComplete(let request, let result):
                completed.insert(request)
                fractions[request] = 1
                if case .modelFile(let url) = result { await receive(.result(url)) }
            case .requestError(_, let error):
                logger.error("Reconstruction error: \(error.localizedDescription, privacy: .public)")
                throw error
            case .invalidSample(let id, let reason): await receive(.rejected(id, reason))
            case .skippedSample(let id): await receive(.rejected(id, "Skipped by Object Capture"))
            case .inputComplete: await receive(.status("Image ingestion complete"))
            case .automaticDownsampling: await receive(.status("Object Capture reduced resolution to fit available resources"))
            case .requestProgressInfo(_, let info):
                if let stage = info.processingStage { await receive(.status(String(describing: stage))) }
                await receive(.remaining(info.estimatedRemainingTime))
            case .processingCancelled: throw CancellationError()
            case .processingComplete:
                guard completed.count == requestCount else { throw CaptureError.message("Object Capture ended without all requested outputs.") }
                return
            case .stitchingIncomplete: await receive(.status("Some images could not be aligned"))
            @unknown default: logger.debug("Additional Object Capture event")
            }
        }
        throw CaptureError.message("Object Capture output stream ended unexpectedly.")
    }
}
