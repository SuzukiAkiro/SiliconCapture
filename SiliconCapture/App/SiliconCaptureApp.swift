// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import SwiftUI
import AppKit

@main
@MainActor
enum SiliconCaptureEntry {
    static func main() async {
        if CommandLine.arguments.contains("--diagnostics") {
            let snapshot = await HardwareMonitor().snapshot(at: URL(fileURLWithPath: FileManager.default.currentDirectoryPath))
            print(snapshot.report)
            return
        }
        SiliconCaptureApp.main()
    }
}

struct SiliconCaptureApp: App {
    @ViewState private var model = AppModel()
    @NSApplicationDelegateAdaptor(CaptureAppDelegate.self) private var delegate
    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
                .onOpenURL { url in model.open(url) }
                .onAppear { delegate.model = model; NSApp.setActivationPolicy(.regular); NSApp.activate(ignoringOtherApps: true) }
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New project", action: model.newProject).keyboardShortcut("n").disabled(model.isBusy)
                Button("Open project", action: model.openProject).keyboardShortcut("o").disabled(model.isBusy)
                Button("Import photographs", action: model.importDialog).keyboardShortcut("i").disabled(model.root == nil || model.isBusy)
            }
            CommandGroup(after: .toolbar) {
                Button("Performance monitor") { model.showPerformance = true }
            }
        }
    }
}

@MainActor
final class CaptureAppDelegate: NSObject, NSApplicationDelegate {
    weak var model: AppModel?
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard model?.hasPendingWork == true else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = String(localized: "An operation is still running")
        alert.informativeText = String(localized: "Cancel the operation and wait for it to finish before quitting.")
        alert.addButton(withTitle: String(localized: "Continue working"))
        alert.runModal()
        return .terminateCancel
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
