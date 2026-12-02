// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

struct ContentView: View {
    @Bindable var model: AppModel
    var body: some View {
        VStack(spacing: 0) {
            NavigationSplitView {
                List(selection: $model.section) {
                    Section(model.project?.name ?? "Silicon Capture") {
                        Label("Photographs", systemImage: "photo.stack").tag("photos")
                        Label("Models", systemImage: "cube").tag("models")
                        Label("History", systemImage: "clock.arrow.circlepath").tag("history")
                    }
                    if let project = model.project, !project.results.isEmpty {
                        Section("Reconstructions") {
                            ForEach(project.results) { result in
                                Button {
                                    model.selectedResult = result.id
                                    model.section = "models"
                                } label: {
                                    VStack(alignment: .leading) {
                                        Text(result.detail.capitalized)
                                        Text(result.date, style: .date).font(.caption).foregroundStyle(.secondary)
                                    }
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
                .navigationSplitViewColumnWidth(min: 140, ideal: 185, max: 260)
                .safeAreaInset(edge: .bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(model.hardware?.objectCaptureSupported == true ? "Object Capture ready" : "Object Capture unavailable",
                              systemImage: model.hardware?.objectCaptureSupported == true ? "checkmark.shield" : "exclamationmark.triangle")
                            .font(.caption).foregroundStyle(model.hardware?.objectCaptureSupported == true ? .green : .orange)
                        Button("Performance", systemImage: "gauge.with.dots.needle.67percent") { model.showPerformance = true }
                            .font(.caption)
                    }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                }
            } content: {
                Group {
                    switch model.section {
                    case "models":
                        if let url = model.modelURL { ModelViewer(url: url).id(url) }
                        else { ContentUnavailableView("No reconstructed models", systemImage: "cube", description: Text("Import photographs and run reconstruction to create a model.")) }
                    case "history": LogView(lines: model.logs)
                    default: PhotoGallery(model: model)
                    }
                }.navigationSplitViewColumnWidth(min: 320, ideal: 650)
            } detail: {
                InspectorView(model: model).navigationSplitViewColumnWidth(min: 240, ideal: 285, max: 340)
            }
            Divider()
            statusBar
            if model.showLog { LogView(lines: model.logs).frame(height: 150) }
        }
        .frame(minWidth: 850, minHeight: 580)
        .navigationTitle(model.project?.name ?? "Silicon Capture")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("New project", systemImage: "doc.badge.plus", action: model.newProject).disabled(model.isBusy)
                Button("Open project", systemImage: "folder", action: model.openProject).disabled(model.isBusy)
                Button("Import", systemImage: "photo.badge.plus", action: model.importDialog).disabled(model.root == nil || model.isBusy)
                Divider()
                if model.isReconstructing { Button("Cancel", systemImage: "stop.fill", action: model.cancel) }
                else {
                    Button("Reconstruct", systemImage: "cube.transparent", action: model.startReconstruction)
                        .disabled(!model.canReconstruct)
                }
                Menu {
                    Button("USDZ") { model.exportModel(obj: false) }.disabled(model.currentResult?.usdzPath == nil)
                    Button("OBJ + textures") { model.exportModel(obj: true) }.disabled(model.currentResult?.objPath == nil)
                } label: { Label("Export", systemImage: "square.and.arrow.up") }
                    .disabled(model.currentResult == nil || model.isBusy)
            }
        }
        .alert("Silicon Capture", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK") { model.errorMessage = nil }
        } message: { Text(model.errorMessage ?? "") }
        .sheet(isPresented: $model.showPerformance) { PerformanceView(model: model) }
        .task {
            while !Task.isCancelled {
                await model.refreshHardware()
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }
    private var statusBar: some View {
        HStack(spacing: 12) {
            if model.isBusy {
                if let progress = model.progress {
                    ProgressView(value: progress).frame(width: 130)
                    Text(progress, format: .percent.precision(.fractionLength(0))).monospacedDigit()
                } else { ProgressView().controlSize(.small) }
            }
            Text(LocalizedStringKey(model.status)).lineLimit(1)
            if let started = model.started { Text(started, style: .relative).monospacedDigit() }
            if let remaining = model.remaining { Text("~\(Int(remaining)) s remaining").foregroundStyle(.secondary) }
            Spacer()
            if let hardware = model.hardware {
                Text(ByteCountFormatter.string(fromByteCount: Int64(hardware.residentBytes), countStyle: .memory))
                Text(hardware.thermal).foregroundStyle(.secondary)
            }
            Button { model.showLog.toggle() } label: { Image(systemName: "terminal") }.help("Operation log")
        }.font(.caption).padding(10).background(.bar)
    }
}

struct InspectorView: View {
    @Bindable var model: AppModel
    var body: some View {
        Form {
            if let photo = model.currentPhoto {
                Section("Photograph") {
                    LabeledContent("File", value: photo.originalName)
                    LabeledContent("Dimensions", value: "\(photo.width) × \(photo.height)")
                    LabeledContent("Camera", value: photo.camera)
                    if !photo.capturedAt.isEmpty { LabeledContent("Captured", value: photo.capturedAt) }
                    Toggle("Include in reconstruction", isOn: Binding(get: { photo.enabled }, set: { model.setEnabled(photo.id, enabled: $0) }))
                        .disabled(model.isBusy)
                }
            }
            Section("Reconstruction") {
                Picker("Detail", selection: $model.options.detail) {
                    ForEach(DetailLevel.allCases) { detail in Text(LocalizedStringKey(detail.rawValue.capitalized)).tag(detail) }
                }
                Toggle("High feature sensitivity", isOn: $model.options.highSensitivity)
                Toggle("Sequential capture", isOn: $model.options.sequential)
                Toggle("Object masking", isOn: $model.options.objectMasking)
                Toggle("Ignore bounding box", isOn: $model.options.ignoreBoundingBox)
                Toggle("Also generate OBJ", isOn: $model.options.includeOBJ)
                Text("Full and Raw require more memory, storage and processing time. Start with Preview or Reduced on a MacBook Air.")
                    .font(.caption).foregroundStyle(.secondary)
            }.disabled(model.isBusy)
            Section("Project") {
                Text("Photographs are copied into the project. Every change is saved automatically.").font(.caption).foregroundStyle(.secondary)
                if let root = model.root {
                    Button("Reveal project in Finder") { NSWorkspace.shared.activateFileViewerSelecting([root]) }
                }
            }
            Section("Scale") {
                Text("Absolute dimensions are uncalibrated. Do not use this MVP for dimensional verification or print scale without external calibration.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }.formStyle(.grouped)
    }
}

struct LogView: View {
    let lines: [String]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 5) {
                if lines.isEmpty { Text("No operations yet").foregroundStyle(.secondary) }
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in Text(line).textSelection(.enabled) }
            }.font(.system(.caption, design: .monospaced)).frame(maxWidth: .infinity, alignment: .leading).padding()
        }
    }
}

struct PerformanceView: View {
    @Bindable var model: AppModel
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Performance monitor").font(.title2.bold())
            Text(model.hardware?.report ?? "Loading diagnostics").font(.system(.body, design: .monospaced)).textSelection(.enabled)
            HStack {
                Button("Save report", action: model.exportDiagnostics)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }.padding(24).frame(minWidth: 580)
    }
}
