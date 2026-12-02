// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI

struct PhotoGallery: View {
    @Bindable var model: AppModel
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Photographs").font(.headline)
                Text("\(model.enabledPhotos.count) / \(model.project?.photos.count ?? 0)").foregroundStyle(.secondary).monospacedDigit()
                Spacer()
                Picker("Sort", selection: $model.sortByDate) {
                    Text("Name").tag(false)
                    Text("Capture time").tag(true)
                }.pickerStyle(.menu).frame(width: 210)
            }.padding(12).background(.bar)
            if model.project == nil {
                ContentUnavailableView {
                    Label("Silicon Capture", systemImage: "camera.aperture")
                } description: {
                    Text("Create a project to reconstruct an object from photographs, entirely on your Mac.")
                } actions: {
                    Button("New project", action: model.newProject).buttonStyle(.borderedProminent)
                    Button("Open project", action: model.openProject)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if model.project?.photos.isEmpty == true {
                ContentUnavailableView {
                    Label("Import photographs", systemImage: "photo.on.rectangle.angled")
                } description: {
                    Text("Drop photographs or folders here. Originals are preserved; copies are stored in the project.")
                } actions: {
                    Button("Import", action: model.importDialog).buttonStyle(.borderedProminent).disabled(model.isBusy)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let root = model.root {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 220))], spacing: 12) {
                        ForEach(model.sortedPhotos) { photo in
                            PhotoTile(photo: photo, root: root, service: model.images,
                                      selected: model.selectedPhoto == photo.id)
                                .onTapGesture { model.selectedPhoto = photo.id }
                                .contextMenu {
                                    Button(photo.enabled ? "Exclude photograph" : "Include photograph") {
                                        model.setEnabled(photo.id, enabled: !photo.enabled)
                                    }.disabled(model.isBusy)
                                    Button("Reveal in Finder") {
                                        if let url = try? projectURL(root, photo.relativePath) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                                    }
                                }
                        }
                    }.padding(14)
                }
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            guard model.root != nil, !model.isBusy else { return false }
            model.importPhotos(urls)
            return true
        }
    }
}

private struct PhotoTile: View {
    let photo: Photo
    let root: URL
    let service: ImageProcessingService
    let selected: Bool
    @ViewState private var image: NSImage?
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 5).fill(.quaternary)
                if let image { Image(nsImage: image).resizable().scaledToFit() }
                else { Image(systemName: "photo").font(.largeTitle).foregroundStyle(.secondary) }
                if !photo.enabled {
                    Image(systemName: "eye.slash.fill").padding(8).background(.regularMaterial, in: Circle())
                }
            }.frame(height: 130).clipped()
            Text(photo.originalName).font(.caption).lineLimit(1)
            Text("\(photo.width) × \(photo.height)").font(.caption2).foregroundStyle(.secondary)
        }
        .padding(8)
        .background(selected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(selected ? Color.accentColor : .clear, lineWidth: 2))
        .opacity(photo.enabled ? 1 : 0.5)
        .task(id: photo.id) {
            if let data = await service.thumbnail(photo, root: root), !Task.isCancelled { image = NSImage(data: data) }
        }
        .onDisappear { image = nil }
        .accessibilityLabel(photo.originalName)
    }
}
