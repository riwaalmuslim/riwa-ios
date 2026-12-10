import Foundation
import SwiftUI

public struct RiwaPrayerSlot: Identifiable, Hashable {
    public let id: String
    public let name: String
    public let time: String
    public let isNext: Bool
}

public struct RiwaWidgetData {
    public let widgetId: String
    public let skin: String
    public let opacity: Double
    public let goldBorder: Bool
    public let arabicDigits: Bool
    public let customBgHex: String
    public let customTextHex: String
    public let customAccentHex: String

    public let location: String
    public let hijriFull: String
    public let nextPrayerName: String
    public let nextPrayerTime: String
    public let nextPrayerCountdown: String
    public let prayers5: [RiwaPrayerSlot]
    public let dua: String
    public let dhikr: String
    public let ayahText: String
    public let ayahRef: String
    public let hasWudu: Bool
    public let ramadanDays: Int
    public let fitrDays: Int
    public let adhaDays: Int
    public let tasbihPhrase: String
    public let tasbihCount: Int
    public let lastPage: Int
    public let khatmahPct: Int
    public let streak: Int

    public static let placeholder = RiwaWidgetData(
        widgetId: "prayers_5",
        skin: "dark_glass",
        opacity: 0.55,
        goldBorder: true,
        arabicDigits: true,
        customBgHex: "#181C2B",
        customTextHex: "#FFFFFF",
        customAccentHex: "#E6C574",
        location: "سلطنة عُمان",
        hijriFull: "رواء المسلم",
        nextPrayerName: "العصر",
        nextPrayerTime: "3:10 م",
        nextPrayerCountdown: "01:24:00",
        prayers5: [
            RiwaPrayerSlot(id: "Fajr", name: "الفجر", time: "5:20", isNext: false),
            RiwaPrayerSlot(id: "Dhuhr", name: "الظهر", time: "12:09", isNext: false),
            RiwaPrayerSlot(id: "Asr", name: "العصر", time: "3:10", isNext: true),
            RiwaPrayerSlot(id: "Maghrib", name: "المغرب", time: "5:30", isNext: false),
            RiwaPrayerSlot(id: "Isha", name: "العشاء", time: "6:55", isNext: false)
        ],
        dua: "اللَّهُمَّ إِنِّي أَسْأَلُكَ الْعَفْوَ وَالْعَافِيَةَ فِي الدُّنْيَا وَالْآخِرَةِ.",
        dhikr: "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ",
        ayahText: "وَلَسَوْفَ يُعْطِيكَ رَبُّكَ فَتَرْضَىٰ",
        ayahRef: "الضحى ٥",
        hasWudu: true,
        ramadanDays: 60,
        fitrDays: 90,
        adhaDays: 160,
        tasbihPhrase: "أَسْتَغْفِرُ اللَّهَ",
        tasbihCount: 33,
        lastPage: 1,
        khatmahPct: 5,
        streak: 1
    )
}

public enum RiwaSharedStorage {
    public static let appGroupId = "group.com.riwa.muslim"
    private static let payloadKey = "riwa_native_widgets_payload"
    private static let muezzinKey = "riwa_selected_muezzin"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupId) ?? UserDefaults.standard
    }

    public static func savePayload(_ json: String) {
        guard !json.isEmpty else { return }
        defaults.set(json, forKey: payloadKey)
        defaults.synchronize()
    }

    public static func loadPayloadString() -> String? {
        defaults.string(forKey: payloadKey)
    }

    public static func saveMuezzin(_ path: String) {
        defaults.set(path, forKey: muezzinKey)
    }

    public static func loadMuezzin() -> String {
        defaults.string(forKey: muezzinKey) ?? "adhans/free1.mp3"
    }

    public static func toArabicDigits(_ text: String, enabled: Bool) -> String {
        guard enabled else { return text }
        let map: [Character: Character] = [
            "0": "٠", "1": "١", "2": "٢", "3": "٣", "4": "٤",
            "5": "٥", "6": "٦", "7": "٧", "8": "٨", "9": "٩"
        ]
        return String(text.map { map[$0] ?? $0 })
    }

    public static func loadWidgetData(preferredType: String? = nil) -> RiwaWidgetData {
        guard let raw = loadPayloadString(),
              let data = raw.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return .placeholder
        }

        let live = root["live"] as? [String: Any] ?? [:]
        var cfg = root["activeConfig"] as? [String: Any] ?? [:]

        if let pref = preferredType, (cfg["id"] as? String) != pref,
           let savedArr = root["savedWidgets"] as? [[String: Any]],
           let match = savedArr.first(where: { ($0["id"] as? String) == pref }) {
            cfg = match
        }

        let arabicDigits = (cfg["arabicDigits"] as? Bool) ?? true
        let skin = (cfg["skin"] as? String) ?? "dark_glass"
        let opacityPct = (cfg["opacity"] as? Int) ?? 55
        let goldBorder = (cfg["goldBorder"] as? Bool) ?? false

        var slots: [RiwaPrayerSlot] = []
        if let arr = live["prayers5"] as? [[String: Any]] {
            for (idx, item) in arr.prefix(5).enumerated() {
                let key = (item["key"] as? String) ?? "p\(idx)"
                let name = (item["name"] as? String) ?? ""
                let rawTime = ((item["time"] as? String) ?? "--:--")
                    .replacingOccurrences(of: "ص", with: "")
                    .replacingOccurrences(of: "م", with: "")
                    .trimmingCharacters(in: .whitespaces)
                let isNext = (item["isNext"] as? Bool) ?? false
                slots.append(RiwaPrayerSlot(
                    id: key,
                    name: name,
                    time: toArabicDigits(rawTime, enabled: arabicDigits),
                    isNext: isNext
                ))
            }
        }
        if slots.count < 5 {
            slots = RiwaWidgetData.placeholder.prayers5
        }

        let wuduObj = live["wudu"] as? [String: Any] ?? [:]

        return RiwaWidgetData(
            widgetId: preferredType ?? (cfg["id"] as? String) ?? "prayers_5",
            skin: skin,
            opacity: max(0.0, min(1.0, Double(opacityPct) / 100.0)),
            goldBorder: goldBorder,
            arabicDigits: arabicDigits,
            customBgHex: (cfg["customBgHex"] as? String) ?? "#181C2B",
            customTextHex: (cfg["customTextHex"] as? String) ?? "#FFFFFF",
            customAccentHex: (cfg["customAccentHex"] as? String) ?? "#E6C574",
            location: (live["location"] as? String) ?? "رواء المسلم",
            hijriFull: (live["hijriFull"] as? String) ?? "رواء المسلم",
            nextPrayerName: (live["nextPrayerName"] as? String) ?? "العصر",
            nextPrayerTime: (live["nextPrayerTime"] as? String) ?? "",
            nextPrayerCountdown: (live["nextPrayerCountdown"] as? String) ?? "00:00",
            prayers5: slots,
            dua: (live["dua"] as? String) ?? RiwaWidgetData.placeholder.dua,
            dhikr: (live["dhikr"] as? String) ?? RiwaWidgetData.placeholder.dhikr,
            ayahText: (live["ayahText"] as? String) ?? RiwaWidgetData.placeholder.ayahText,
            ayahRef: (live["ayahRef"] as? String) ?? RiwaWidgetData.placeholder.ayahRef,
            hasWudu: (wuduObj["hasWudu"] as? Bool) ?? false,
            ramadanDays: (live["ramadanDays"] as? Int) ?? 0,
            fitrDays: (live["fitrDays"] as? Int) ?? 0,
            adhaDays: (live["adhaDays"] as? Int) ?? 0,
            tasbihPhrase: (live["tasbihPhrase"] as? String) ?? "أَسْتَغْفِرُ اللَّهَ",
            tasbihCount: (live["tasbihCount"] as? Int) ?? 0,
            lastPage: (live["lastPage"] as? Int) ?? 1,
            khatmahPct: (live["khatmahPct"] as? Int) ?? 0,
            streak: (live["streak"] as? Int) ?? 1
        )
    }
}

public extension Color {
    init(riwaHex: String) {
        let hex = riwaHex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r, g, b: UInt64
        switch hex.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (13, 92, 83)
        }
        self.init(.sRGB, red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, opacity: 1)
    }
}
