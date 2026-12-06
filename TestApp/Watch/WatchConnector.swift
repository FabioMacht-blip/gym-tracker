import Foundation
import WatchConnectivity

/// Schickt die Trainings-Zusammenfassung von der Watch an das iPhone.
final class WatchConnector: NSObject, WCSessionDelegate {
    static let shared = WatchConnector()

    private override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func send(summary: String) {
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        // transferUserInfo wird zugestellt, sobald das iPhone erreichbar ist (Warteschlange).
        session.transferUserInfo(["summary": summary])
        if session.isReachable {
            session.sendMessage(["summary": summary], replyHandler: nil, errorHandler: nil)
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
}
