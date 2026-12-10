import Foundation
import UserNotifications

final class RiwaNotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = RiwaNotificationManager()
    private override init() {}

    func configure() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }

    private func resolveNotificationSound(for muezzinPath: String) -> UNNotificationSound {
        let baseName = URL(fileURLWithPath: muezzinPath).deletingPathExtension().lastPathComponent
        let candidates = ["\(baseName).caf", "\(baseName).mp3", "\(baseName).wav"]
        for fileName in candidates {
            let parts = fileName.split(separator: ".")
            if parts.count == 2,
               Bundle.main.path(forResource: String(parts[0]), ofType: String(parts[1])) != nil {
                return UNNotificationSound(named: UNNotificationSoundName(rawValue: fileName))
            }
        }
        return .default
    }

    func showInstant(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title.isEmpty ? "🕌 رواء المسلم" : title
        content.body = body
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let req = UNNotificationRequest(identifier: "riwa_inst_\(Int(Date().timeIntervalSince1970))", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
    }

    func showDelayed(title: String, body: String, delayMs: Double) {
        let seconds = max(1.0, delayMs / 1000.0)
        let content = UNMutableNotificationContent()
        content.title = title.isEmpty ? "🕌 رواء المسلم" : title
        content.body = body
        content.sound = resolveNotificationSound(for: RiwaSharedStorage.loadMuezzin())

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let req = UNNotificationRequest(identifier: "riwa_delay_\(Int(Date().timeIntervalSince1970))", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
    }

    func schedulePrayers(jsonArrayString: String) {
        guard let data = jsonArrayString.data(using: .utf8),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return }

        let center = UNUserNotificationCenter.current()
        let oldIds = (0..<60).map { "riwa_prayer_\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: oldIds)

        let defaultMuezzin = RiwaSharedStorage.loadMuezzin()
        let nowMs = Date().timeIntervalSince1970 * 1000.0

        for (index, obj) in arr.prefix(55).enumerated() {
            let muted = (obj["muted"] as? Bool) ?? false
            if muted { continue }

            let triggerMs = (obj["triggerAtMillis"] as? Double) ?? 0
            let deltaSec = (triggerMs - nowMs) / 1000.0
            if deltaSec <= 2 { continue }

            let title = (obj["title"] as? String) ?? "🕌 رواء المسلم"
            let body = (obj["body"] as? String) ?? "حان الآن موعد الصلاة"
            let muezzin = (obj["muezzin"] as? String) ?? defaultMuezzin

            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = resolveNotificationSound(for: muezzin)

            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: deltaSec, repeats: false)
            let req = UNNotificationRequest(identifier: "riwa_prayer_\(index)", content: content, trigger: trigger)
            center.add(req, withCompletionHandler: nil)
        }
    }
}
