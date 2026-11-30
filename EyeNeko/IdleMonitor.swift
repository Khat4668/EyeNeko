import Foundation
import CoreGraphics
import IOKit
import IOKit.pwr_mgt

/// Узнает у системы, давно ли пользователь что-то делал, и не смотрит ли он видео.
enum IdleMonitor {
    /// Сколько секунд прошло с последнего движения мыши, нажатия клавиши или касания трекпада
    static func secondsSinceLastInput() -> TimeInterval {
        guard let anyInput = CGEventType(rawValue: ~0) else {
            return 0
        }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }

    /// Держит ли какое-то приложение экран включенным.
    /// Так делают видеоплееры, браузеры во время видео, Zoom и т.п.
    static func isSomeoneKeepingDisplayAwake() -> Bool {
        var assertionsRef: Unmanaged<CFDictionary>?
        let result = IOPMCopyAssertionsByProcess(&assertionsRef)
        guard result == kIOReturnSuccess, let unmanaged = assertionsRef else {
            return false
        }
        let assertions = unmanaged.takeRetainedValue() as NSDictionary
        let ownPid = ProcessInfo.processInfo.processIdentifier

        for (pid, list) in assertions {
            if let pidNumber = pid as? NSNumber, pidNumber.int32Value == ownPid {
                continue
            }
            guard let items = list as? [NSDictionary] else {
                continue
            }
            for item in items {
                let type = item["AssertType"] as? String ?? ""
                if type == "PreventUserIdleDisplaySleep" || type == "NoDisplaySleepAssertion" {
                    return true
                }
            }
        }
        return false
    }
}
