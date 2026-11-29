import AudioToolbox
import Combine
import Foundation
import UIKit
import UserNotifications

/// 倒计时引擎。
///
/// 设计要点：剩余时间不存在"每次 tick 减 0.1 秒"，而是记录一个结束时刻 endDate，
/// 每次刷新用 endDate - now 算出剩余量。这样即使 App 被切到后台、计时器被系统挂起，
/// 回到前台时显示的时间依然准确，不会出现"后台不计时"的偏差。
final class TimerEngine: ObservableObject {
    enum Phase: Equatable {
        case idle      // 未开始
        case running   // 计时中
        case paused    // 已暂停
        case finished  // 时间到
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var remaining: TimeInterval = 5 * 60
    @Published private(set) var duration: TimeInterval = 5 * 60

    private var endDate: Date?
    private var ticker: AnyCancellable?
    private let notificationID = "timer.finished"

    /// 0 → 1，用于圆环填充
    var progress: Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, 1 - remaining / duration))
    }

    var canSelectPreset: Bool {
        phase == .idle || phase == .finished
    }

    // MARK: - 外部操作

    func select(duration seconds: TimeInterval) {
        guard canSelectPreset, seconds > 0 else { return }
        stopTicker()
        cancelNotification()
        duration = seconds
        remaining = seconds
        phase = .idle
    }

    func start() {
        guard duration > 0 else { return }
        remaining = duration
        endDate = Date().addingTimeInterval(duration)
        phase = .running
        startTicker()
        scheduleNotification(after: duration)
        setIdleTimerDisabled(true)
    }

    func pause() {
        guard phase == .running else { return }
        remaining = max(0, secondsLeft())
        endDate = nil
        phase = .paused
        stopTicker()
        cancelNotification()
        setIdleTimerDisabled(false)
    }

    func resume() {
        guard phase == .paused else { return }
        endDate = Date().addingTimeInterval(remaining)
        phase = .running
        startTicker()
        scheduleNotification(after: remaining)
        setIdleTimerDisabled(true)
    }

    func toggle() {
        switch phase {
        case .idle, .finished: start()
        case .running: pause()
        case .paused: resume()
        }
    }

    func reset() {
        stopTicker()
        cancelNotification()
        endDate = nil
        phase = .idle
        remaining = duration
        setIdleTimerDisabled(false)
    }

    /// App 回到前台时调用，用真实时间校正显示
    func refresh() {
        guard phase == .running else { return }
        let left = secondsLeft()
        if left <= 0 {
            finish()
        } else {
            remaining = left
        }
    }

    // MARK: - 内部

    private func secondsLeft() -> TimeInterval {
        guard let endDate = endDate else { return remaining }
        return endDate.timeIntervalSinceNow
    }

    private func startTicker() {
        stopTicker()
        ticker = Timer.publish(every: 0.1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let strongSelf = self, strongSelf.phase == .running else { return }
                strongSelf.refresh()
            }
    }

    private func stopTicker() {
        ticker?.cancel()
        ticker = nil
    }

    private func finish() {
        stopTicker()
        cancelNotification()
        endDate = nil
        remaining = 0
        phase = .finished
        setIdleTimerDisabled(false)
        alert()
    }

    /// 响铃 + 震动 + 触感反馈
    private func alert() {
        AudioServicesPlaySystemSound(1005)
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private func setIdleTimerDisabled(_ disabled: Bool) {
        UIApplication.shared.isIdleTimerDisabled = disabled
    }

    // MARK: - 本地通知（App 在后台或锁屏时提醒）

    private func scheduleNotification(after seconds: TimeInterval) {
        guard seconds > 1 else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }

            let content = UNMutableNotificationContent()
            content.title = "时间到"
            content.body = "你的计时已经结束。"
            content.sound = .default

            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
            let request = UNNotificationRequest(
                identifier: self.notificationID,
                content: content,
                trigger: trigger
            )
            center.add(request, withCompletionHandler: nil)
        }
    }

    private func cancelNotification() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [notificationID])
    }
}
