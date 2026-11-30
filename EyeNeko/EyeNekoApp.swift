import Foundation
import AppKit
import SwiftUI

@main
struct EyeNekoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var scheduler = BreakScheduler.shared

    init() {
        Prefs.registerDefaults()
    }

    var body: some Scene {
        MenuBarExtra {
            MenuContent(scheduler: scheduler)
        } label: {
            Image(nsImage: scheduler.isPaused ? MenuBarIcon.sleeping : MenuBarIcon.awake)
        }
        .menuBarExtraStyle(.menu)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        // Только строка меню, без иконки в доке и в Cmd+Tab
        NSApp.setActivationPolicy(.accessory)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        BreakScheduler.shared.start()
    }
}
