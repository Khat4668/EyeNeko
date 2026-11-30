import Foundation
import AppKit
import SwiftUI

/// Меню, которое открывается по иконке в строке меню
struct MenuContent: View {
    let scheduler: BreakScheduler

    var body: some View {
        Text(scheduler.statusText)

        Divider()

        Button("Короткий перерыв сейчас") {
            scheduler.startNow(.short)
        }
        Button("Длинный перерыв сейчас") {
            scheduler.startNow(.long)
        }

        Divider()

        if scheduler.isPaused {
            Button("Возобновить") {
                scheduler.resume()
            }
        } else {
            Menu("Пауза") {
                Button("На 1 час") {
                    scheduler.pause(for: 3600)
                }
                Button("На 3 часа") {
                    scheduler.pause(for: 3 * 3600)
                }
                Button("До завтра") {
                    scheduler.pauseUntilTomorrow()
                }
                Button("Пока не включу") {
                    scheduler.pauseIndefinitely()
                }
            }
        }

        Divider()

        Button("Настройки...") {
            SettingsWindow.shared.show()
        }
        .keyboardShortcut(",")

        Button("Выйти из EyeNeko") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
