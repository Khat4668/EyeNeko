import Foundation
import AppKit
import SwiftUI

/// Меню, которое открывается по иконке в строке меню
struct MenuContent: View {
    let scheduler: BreakScheduler

    var body: some View {
        Text(scheduler.statusText)

        Divider()

        Button("Short break now") {
            scheduler.startNow(.short)
        }
        Button("Long break now") {
            scheduler.startNow(.long)
        }

        Divider()

        if scheduler.isPaused {
            Button("Resume") {
                scheduler.resume()
            }
        } else {
            Menu("Pause") {
                Button("For 1 hour") {
                    scheduler.pause(for: 3600)
                }
                Button("For 3 hours") {
                    scheduler.pause(for: 3 * 3600)
                }
                Button("Until tomorrow") {
                    scheduler.pauseUntilTomorrow()
                }
                Button("Until I turn it back on") {
                    scheduler.pauseIndefinitely()
                }
            }
        }

        Divider()

        Button("Settings…") {
            SettingsWindow.shared.show()
        }
        .keyboardShortcut(",")

        Button("Quit EyeNeko") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
