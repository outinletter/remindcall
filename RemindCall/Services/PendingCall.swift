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
    private static let grace: TimeInterval = 4
    private var discardTask: Task<Void, Never>?

    func begin(key: String, name: String) {
        discardTask?.cancel()
        pending = (key, name, .now)
        promptShown = false
    }

    func scenePhaseChanged(_ phase: ScenePhase) {
        guard let pending else { return }
        switch phase {
        case .inactive:
            promptShown = true
        case .active:
            if Date.now.timeIntervalSince(pending.date) > Self.timeout { self.pending = nil; return }
            // 확인창이 닫힐 때 잠깐 active가 되었다가 곧바로 백그라운드로 가는 경우가 있어, 바로 버리지 않고 잠시 기다린다.
            // 취소했다면 계속 active이므로 유예가 지나면 버린다.
            if promptShown {
                discardTask?.cancel()
                let date = pending.date
                discardTask = Task { [weak self] in
                    try? await Task.sleep(for: .seconds(Self.grace))
                    guard !Task.isCancelled, let self, self.pending?.date == date else { return }
                    self.pending = nil
                }
            }
        case .background:
            discardTask?.cancel()
            let fresh = Date.now.timeIntervalSince(pending.date) <= Self.timeout
            self.pending = nil
            if fresh { record(pending.key, name: pending.name) }
        @unknown default: break
        }
    }

    private func record(_ key: String, name: String) {
        // 앱이 곧 중단되므로 백그라운드 작업 시간을 확보하고 즉시 저장한다(저장 전에 중단되면 목록에 안 남음).
        var taskID = UIBackgroundTaskIdentifier.invalid
        taskID = UIApplication.shared.beginBackgroundTask { UIApplication.shared.endBackgroundTask(taskID) }
        if let context = Store.shared?.mainContext {
            context.insert(CallLog(phoneKey: key))
            try? context.save()
        }
        if taskID != .invalid { UIApplication.shared.endBackgroundTask(taskID) }
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "postCallEnabled") {
            let minutes = defaults.object(forKey: "postCallMinutes") as? Int ?? 10
            NotificationManager.shared.schedulePostCall(name: name, phoneKey: key, afterMinutes: minutes)
        }
    }
}
