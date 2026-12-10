import WidgetKit
import SwiftUI

struct RiwaTimelineEntry: TimelineEntry {
    let date: Date
    let data: RiwaWidgetData
}

struct RiwaWidgetProvider: TimelineProvider {
    let preferredType: String

    func placeholder(in context: Context) -> RiwaTimelineEntry {
        RiwaTimelineEntry(date: Date(), data: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (RiwaTimelineEntry) -> Void) {
        completion(RiwaTimelineEntry(date: Date(), data: RiwaSharedStorage.loadWidgetData(preferredType: preferredType)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<RiwaTimelineEntry>) -> Void) {
        let now = Date()
        let entry = RiwaTimelineEntry(date: now, data: RiwaSharedStorage.loadWidgetData(preferredType: preferredType))
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

extension View {
    @ViewBuilder
    func riwaWidgetCanvasBackground(_ data: RiwaWidgetData) -> some View {
        let bg = RiwaWidgetThemeView(data: data)
        if #available(iOS 17.0, *) {
            self.containerBackground(for: .widget) { bg }
        } else {
            self.frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(bg)
        }
    }
}

struct RiwaWidgetThemeView: View {
    let data: RiwaWidgetData

    var body: some View {
        ZStack {
            switch data.skin {
            case "emerald":
                LinearGradient(colors: [Color(riwaHex: "#0D5C53"), Color(riwaHex: "#072421")], startPoint: .topLeading, endPoint: .bottomTrailing)
            case "oled":
                Color(riwaHex: "#06080A")
            case "mushaf":
                LinearGradient(colors: [Color(riwaHex: "#FDF7E7"), Color(riwaHex: "#F2E5C6")], startPoint: .top, endPoint: .bottom)
            case "crimson":
                LinearGradient(colors: [Color(riwaHex: "#54161E"), Color(riwaHex: "#240A0F")], startPoint: .topLeading, endPoint: .bottomTrailing)
            case "dusk_sunset":
                LinearGradient(colors: [Color(riwaHex: "#3D6AA2"), Color(riwaHex: "#EBA098"), Color(riwaHex: "#EA5AAE")], startPoint: .top, endPoint: .bottom)
            case "dawn_blue":
                LinearGradient(colors: [Color(riwaHex: "#0F2044"), Color(riwaHex: "#1E5682"), Color(riwaHex: "#D4AF5A")], startPoint: .topLeading, endPoint: .bottomTrailing)
            case "custom":
                Color(riwaHex: data.customBgHex)
            default:
                LinearGradient(colors: [Color(riwaHex: "#151924"), Color(riwaHex: "#0B1413")], startPoint: .top, endPoint: .bottom)
            }
        }
    }
}

private func primaryTextColor(_ data: RiwaWidgetData) -> Color {
    if data.skin == "mushaf" || data.skin == "light_glass" { return Color(riwaHex: "#1A150E") }
    if data.skin == "custom" { return Color(riwaHex: data.customTextHex) }
    return .white
}

private func accentTextColor(_ data: RiwaWidgetData) -> Color {
    if data.skin == "mushaf" { return Color(riwaHex: "#8C641C") }
    if data.skin == "custom" { return Color(riwaHex: data.customAccentHex) }
    return Color(riwaHex: "#E6C574")
}

struct RiwaPrayers5WidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: RiwaTimelineEntry

    var body: some View {
        let d = entry.data
        let txt = primaryTextColor(d)
        let acc = accentTextColor(d)

        Group {
            if #available(iOS 16.0, *), family == .accessoryRectangular {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("🕌 \(d.nextPrayerName) • \(d.nextPrayerTime)")
                        .font(.caption.bold())
                    Text(d.location)
                        .font(.caption2)
                        .opacity(0.8)
                }
                .environment(\.layoutDirection, .rightToLeft)
            } else if #available(iOS 16.0, *), family == .accessoryInline {
                Text("🕌 \(d.nextPrayerName) \(d.nextPrayerTime)")
            } else if family == .systemSmall {
                VStack(spacing: 6) {
                    Text("⏳ الصلاة القادمة")
                        .font(.caption2.bold())
                        .foregroundColor(acc)
                    Text(d.nextPrayerName)
                        .font(.title2.bold())
                        .foregroundColor(txt)
                    Text(d.nextPrayerTime)
                        .font(.headline.bold())
                        .foregroundColor(acc)
                    Text(d.location)
                        .font(.caption2)
                        .foregroundColor(txt.opacity(0.75))
                        .lineLimit(1)
                }
                .padding(10)
                .environment(\.layoutDirection, .rightToLeft)
                .riwaWidgetCanvasBackground(d)
            } else {
                VStack(spacing: 8) {
                    HStack {
                        Text("🕌 \(d.location)")
                            .font(.caption2.bold())
                            .foregroundColor(acc)
                        Spacer()
                        Text(d.hijriFull)
                            .font(.caption2)
                            .foregroundColor(txt.opacity(0.7))
                            .lineLimit(1)
                    }
                    HStack(spacing: 4) {
                        ForEach(d.prayers5) { slot in
                            VStack(spacing: 4) {
                                Text(slot.name)
                                    .font(.caption2.weight(slot.isNext ? .bold : .regular))
                                    .foregroundColor(slot.isNext ? acc : txt.opacity(0.7))
                                Text(slot.time)
                                    .font(.caption.weight(slot.isNext ? .bold : .medium))
                                    .foregroundColor(slot.isNext ? txt : txt.opacity(0.75))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(slot.isNext ? Color.white.opacity(0.14) : Color.clear)
                            .cornerRadius(10)
                        }
                    }
                }
                .padding(12)
                .environment(\.layoutDirection, .rightToLeft)
                .riwaWidgetCanvasBackground(d)
            }
        }
    }
}

struct RiwaPrayers5Widget: Widget {
    let kind = "RiwaPrayers5Widget"

    private var families: [WidgetFamily] {
        var list: [WidgetFamily] = [.systemSmall, .systemMedium]
        if #available(iOS 16.0, *) {
            list.append(contentsOf: [.accessoryRectangular, .accessoryInline])
        }
        return list
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: RiwaWidgetProvider(preferredType: "prayers_5")) { entry in
            RiwaPrayers5WidgetView(entry: entry)
        }
        .configurationDisplayName("مواقيت الصلوات الخمس")
        .description("يعرض مواقيت الصلاة لمدينتك مع تمييز الصلاة القادمة.")
        .supportedFamilies(families)
    }
}

struct RiwaDuaAyahWidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: RiwaTimelineEntry

    var body: some View {
        let d = entry.data
        let txt = primaryTextColor(d)
        let acc = accentTextColor(d)

        Group {
            if #available(iOS 16.0, *), family == .accessoryRectangular {
                Text(d.dhikr)
                    .font(.caption.bold())
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .environment(\.layoutDirection, .rightToLeft)
            } else {
                VStack(spacing: 6) {
                    Text("﴿ \(d.ayahText) ﴾")
                        .font(.system(size: family == .systemSmall ? 15 : 18, weight: .bold, design: .serif))
                        .foregroundColor(txt)
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                    Text(d.ayahRef)
                        .font(.caption2.bold())
                        .foregroundColor(acc)
                }
                .padding(14)
                .environment(\.layoutDirection, .rightToLeft)
                .riwaWidgetCanvasBackground(d)
            }
        }
    }
}

struct RiwaDuaAyahWidget: Widget {
    let kind = "RiwaDuaAyahWidget"

    private var families: [WidgetFamily] {
        var list: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge]
        if #available(iOS 16.0, *) {
            list.append(.accessoryRectangular)
        }
        return list
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: RiwaWidgetProvider(preferredType: "quran_ayah")) { entry in
            RiwaDuaAyahWidgetView(entry: entry)
        }
        .configurationDisplayName("آيات وأذكار رواء")
        .description("آية قرآنية وذكر مختار بتصميم متناسق للشاشة الرئيسية وشاشة القفل.")
        .supportedFamilies(families)
    }
}

struct RiwaRamadanWidgetView: View {
    let entry: RiwaTimelineEntry

    var body: some View {
        let d = entry.data
        let txt = primaryTextColor(d)
        let acc = accentTextColor(d)
        let fmt: (Int) -> String = { RiwaSharedStorage.toArabicDigits(String($0), enabled: d.arabicDigits) }

        VStack(spacing: 8) {
            HStack {
                Text("المناسبة").font(.caption2).foregroundColor(txt.opacity(0.65))
                Spacer()
                Text("الأيام").font(.caption2).foregroundColor(txt.opacity(0.65))
            }
            HStack {
                Text("🌙 رمضان").font(.caption.bold()).foregroundColor(acc)
                Spacer()
                Text(fmt(d.ramadanDays)).font(.subheadline.bold()).foregroundColor(acc)
            }
            HStack {
                Text("عيد الفطر").font(.caption.bold()).foregroundColor(txt)
                Spacer()
                Text(fmt(d.fitrDays)).font(.caption.bold()).foregroundColor(txt.opacity(0.85))
            }
            HStack {
                Text("عيد الأضحى").font(.caption.bold()).foregroundColor(txt)
                Spacer()
                Text(fmt(d.adhaDays)).font(.caption.bold()).foregroundColor(txt.opacity(0.85))
            }
        }
        .padding(14)
        .environment(\.layoutDirection, .rightToLeft)
        .riwaWidgetCanvasBackground(d)
    }
}

struct RiwaRamadanWidget: Widget {
    let kind = "RiwaRamadanWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: RiwaWidgetProvider(preferredType: "ramadan_eid")) { entry in
            RiwaRamadanWidgetView(entry: entry)
        }
        .configurationDisplayName("رمضان والأعياد")
        .description("العد التنازلي المتبقي لشهر رمضان وعيدَي الفطر والأضحى.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct RiwaKhatmahWuduWidgetView: View {
    let entry: RiwaTimelineEntry

    var body: some View {
        let d = entry.data
        let txt = primaryTextColor(d)
        let acc = accentTextColor(d)
        let fmt: (Int) -> String = { RiwaSharedStorage.toArabicDigits(String($0), enabled: d.arabicDigits) }

        VStack(spacing: 6) {
            Text("📖 ورد الختمة (\(fmt(d.khatmahPct))%)")
                .font(.caption.bold())
                .foregroundColor(acc)
            Text("صفحة \(fmt(d.lastPage)) / ٦٠٤")
                .font(.subheadline.bold())
                .foregroundColor(txt)
            Text(d.hasWudu ? "💧 على وضوء" : "✋ لست على وضوء")
                .font(.caption2.bold())
                .foregroundColor(d.hasWudu ? Color(riwaHex: "#34D399") : txt.opacity(0.8))
            Text("🔥 التزام: \(fmt(d.streak)) يوم")
                .font(.caption2)
                .foregroundColor(txt.opacity(0.7))
        }
        .padding(12)
        .environment(\.layoutDirection, .rightToLeft)
        .riwaWidgetCanvasBackground(d)
    }
}

struct RiwaKhatmahWuduWidget: Widget {
    let kind = "RiwaKhatmahWuduWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: RiwaWidgetProvider(preferredType: "khatmah_ring")) { entry in
            RiwaKhatmahWuduWidgetView(entry: entry)
        }
        .configurationDisplayName("الختمة ومتابعة الوضوء")
        .description("يعرض تقدمك في الختمة القرآنية وحالة الوضوء وسلسلة الالتزام.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct RiwaWidgetsBundle: WidgetBundle {
    var body: some Widget {
        RiwaPrayers5Widget()
        RiwaDuaAyahWidget()
        RiwaRamadanWidget()
        RiwaKhatmahWuduWidget()
    }
}
