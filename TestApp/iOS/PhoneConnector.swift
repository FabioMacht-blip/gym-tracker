import Foundation
import Observation
import WatchConnectivity

/// Prüft die Verbindung zur Apple Watch und empfängt Trainings-Zusammenfassungen von dort.
@MainActor
@Observable
final class PhoneConnector: NSObject, WCSessionDelegate {
    var isSupported = WCSession.isSupported()
    var isPaired = false
    var isWatchAppInstalled = false
    var lastMessage: String?

    override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    private func apply(paired: Bool, installed: Bool) {
        isPaired = paired
        isWatchAppInstalled = installed
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let paired = session.isPaired
        let installed = session.isWatchAppInstalled
        Task { @MainActor in self.apply(paired: paired, installed: installed) }
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        let paired = session.isPaired
        let installed = session.isWatchAppInstalled
        Task { @MainActor in self.apply(paired: paired, installed: installed) }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        let summary = userInfo["summary"] as? String
        Task { @MainActor in self.lastMessage = summary }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        let summary = message["summary"] as? String
        Task { @MainActor in self.lastMessage = summary }
    }
}
