import CoreText
import SwiftUI
import WidgetKit

/// The app's widgets: the podium and one card.
@main
struct CarnivinionWidgets: WidgetBundle {
    init() {
        for name in ["GrenzeGotisch", "AlegreyaSans-Bold"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }

    var body: some Widget {
        PodiumWidget()
        CardWidget()
    }
}

/// The podium on the home screen: the leader in the small widget, the top three in the medium one.
struct PodiumWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "podium", provider: Provider()) { entry in
            PodiumWidgetView(snapshot: entry.snapshot)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [Color(red: 0.98, green: 0.96, blue: 0.91), Color(red: 0.95, green: 0.90, blue: 0.78)],
                                   startPoint: .top, endPoint: .bottom)
                }
        }
        .configurationDisplayName("Podium")
        .description("Carnivinion · Top 3")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct Entry: TimelineEntry {
    var date = Date()
    var snapshot: PodiumSnapshot
}

struct Provider: TimelineProvider {
    static let sample: PodiumSnapshot = {
        var s = PodiumSnapshot()
        s.top = [.init(name: "Steve", percent: 139, wins: 10), .init(name: "Ann", percent: 120, wins: 2),
                 .init(name: "Ashish", percent: 94, wins: 2)]
        s.winsWord = "Siege"
        return s
    }()

    func placeholder(in context: Context) -> Entry { Entry(snapshot: Self.sample) }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(snapshot: context.isPreview ? PodiumSnapshot.read() ?? Self.sample : PodiumSnapshot.read() ?? PodiumSnapshot()))
    }

    /// The app asks for a reload whenever the results change, so one entry is enough.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [Entry(snapshot: PodiumSnapshot.read() ?? PodiumSnapshot())], policy: .never))
    }
}

let red = Color(red: 0xA8 / 255, green: 0x32 / 255, blue: 0x2D / 255)
let blue = Color(red: 0x2F / 255, green: 0x4F / 255, blue: 0x8F / 255)
let green = Color(red: 0x3F / 255, green: 0x6B / 255, blue: 0x3A / 255)
let gold = Color(red: 0xD6 / 255, green: 0xA0 / 255, blue: 0x32 / 255)
let ink = Color(red: 0x2B / 255, green: 0x21 / 255, blue: 0x18 / 255)
let muted = Color(red: 0x6B / 255, green: 0x5A / 255, blue: 0x47 / 255)

struct PodiumWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let snapshot: PodiumSnapshot

    var body: some View {
        if snapshot.top.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "crown.fill").font(.system(size: 30)).foregroundStyle(gold).accessibilityHidden(true)
                Text(snapshot.empty.isEmpty ? "Carnivinion" : snapshot.empty)
                    .font(.custom("Alegreya Sans", size: 14).bold()).foregroundStyle(muted).multilineTextAlignment(.center)
            }
        } else if family == .systemSmall {
            leader(snapshot.top[0])
        } else {
            podium
        }
    }

    private func leader(_ place: PodiumSnapshot.Place) -> some View {
        VStack(spacing: 4) {
            Image(systemName: "crown.fill").font(.system(size: 28)).foregroundStyle(gold).accessibilityHidden(true)
            Text(place.name).font(.custom("Grenze Gotisch", size: 26).weight(.heavy)).foregroundStyle(ink)
                .lineLimit(1).minimumScaleFactor(0.5)
            Text("\(place.percent) % · \(place.wins) \(snapshot.winsWord)")
                .font(.custom("Alegreya Sans", size: 13).bold()).foregroundStyle(muted)
        }
    }

    /// Second, first, third side by side, the middle one highest (web `.podium`).
    private var podium: some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach([1, 0, 2], id: \.self) { index in
                if index < snapshot.top.count {
                    stand(snapshot.top[index], place: index + 1)
                } else {
                    Color.clear.frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func stand(_ place: PodiumSnapshot.Place, place number: Int) -> some View {
        VStack(spacing: 2) {
            if number == 1 { Image(systemName: "crown.fill").font(.system(size: 16)).foregroundStyle(gold).accessibilityHidden(true) }
            Text(place.name).font(.custom("Grenze Gotisch", size: 17).weight(.heavy)).foregroundStyle(ink)
                .lineLimit(1).minimumScaleFactor(0.5)
            Text("\(place.percent) %").font(.custom("Alegreya Sans", size: 11).bold()).foregroundStyle(muted)
            Text("\(number)")
                .font(Figures.fair(22)).offset(y: -22 * Figures.fairDrop)
                .foregroundStyle(Color(red: 0.96, green: 0.85, blue: 0.56))
                .frame(maxWidth: .infinity)
                .frame(height: [56, 42, 32][number - 1])
                .background(RoundedRectangle(cornerRadius: 6).fill([red, blue, green][number - 1]))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(gold, lineWidth: 1.5))
        }
        .frame(maxWidth: .infinity)
    }
}
