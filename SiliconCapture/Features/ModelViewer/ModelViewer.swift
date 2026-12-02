// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI
import SceneKit

private actor SceneLoader {
    func load(_ url: URL) throws -> sending SCNScene {
        try SCNScene(url: url, options: [.checkConsistency: true])
    }
}

struct ModelViewer: View {
    let url: URL
    @ViewState private var scene: SCNScene?
    @ViewState private var error: String?
    @ViewState private var wireframe = false
    private let loader = SceneLoader()

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label("Model viewer", systemImage: "cube.transparent")
                Spacer()
                Toggle("Wireframe", isOn: $wireframe).toggleStyle(.button)
                Button("Reset view", systemImage: "arrow.counterclockwise") { scene = nil; Task { await load() } }
            }.padding(10).background(.bar)
            if let error {
                ContentUnavailableView("Unable to load model", systemImage: "exclamationmark.triangle", description: Text(error))
            } else if let scene {
                SceneCanvas(scene: scene, wireframe: wireframe)
                    .overlay(alignment: .bottomLeading) {
                        Text("Drag to orbit · Scroll to zoom · Option-drag to pan")
                            .font(.caption).padding(8).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6)).padding()
                    }
            } else {
                ProgressView("Loading model").frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }.task(id: url) { await load() }
    }
    private func load() async {
        error = nil
        do {
            let loaded = try await loader.load(url)
            guard !Task.isCancelled else { return }
            loaded.background.contents = NSColor.windowBackgroundColor
            scene = loaded
        } catch { self.error = error.localizedDescription }
    }
}

private struct SceneCanvas: NSViewRepresentable {
    let scene: SCNScene
    let wireframe: Bool
    func makeNSView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero, options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
        view.allowsCameraControl = true
        view.autoenablesDefaultLighting = true
        view.antialiasingMode = .multisampling4X
        view.scene = scene
        return view
    }
    func updateNSView(_ view: SCNView, context: Context) {
        if view.scene !== scene { view.scene = scene }
        view.debugOptions = wireframe ? [.showWireframe] : []
    }
}
