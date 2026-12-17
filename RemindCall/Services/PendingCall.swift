import Foundation
import SwiftData
import SwiftUI

/// iOS는 전화 연결 확인창에서 '취소'를 눌렀는지 알려 주지 않는다.
/// 그래서 발신을 누르면 일단 보류해 두고, 확인창이 뜬 뒤 앱이 백그라운드로 가면(전화 화면으로 넘어감) 통화로 기록한다.
/// 확인창이 닫히고 앱이 다시 활성 상태가 되면 취소로 보고 버린다.
@MainActor
final class PendingCall {
    static let shared = PendingCall()

    private var pending: (key: String, name: String, date: Date)?
    private var promptShown = false
    private static let timeout: TimeInterval = 60

    func begin(key: String, name: String) {
        pending = (key, name, .now)
        promptShown = false
    }

    func scenePhaseChanged(_ phase: ScenePhase) {
        guard let pending else { return }
        switch phase {
        case .inactive:
            promptShown = true
        case .active:
            if promptShown || Date.now.timeIntervalSince(pending.date) > Self.timeout { self.pending = nil }
        case .background:
            let fresh = Date.now.timeIntervalSince(pending.date) <= Self.timeout
            self.pending = nil
            if fresh { record(pending.key, name: pending.name) }
        @unknown default: break
        }
    }

    private func record(_ key: String, name: String) {
        Store.shared?.mainContext.insert(CallLog(phoneKey: key))
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "postCallEnabled") {
            let minutes = defaults.object(forKey: "postCallMinutes") as? Int ?? 10
            NotificationManager.shared.schedulePostCall(name: name, phoneKey: key, afterMinutes: minutes)
        }
    }
}
