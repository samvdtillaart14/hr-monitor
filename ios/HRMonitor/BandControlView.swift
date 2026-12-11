import SwiftUI

/// Tiklogboek: elke dubbeltik die de app ziet, met wat ermee gebeurde (laatste 30, bewaard).
@MainActor
final class BandTapLog: ObservableObject {
    static let shared = BandTapLog()
    enum Kind: String, Codable { case counted, started, stopped, alarm, ignored }
    struct Entry: Codable, Identifiable {
        var id = UUID()
        var time: Date
        var kind: Kind
        var text: String
    }
    @Published private(set) var entries: [Entry] = []
    private static let key = "band.tapLog"
    private init() {
        entries = UserDefaults.standard.data(forKey: Self.key).flatMap { try? JSONDecoder().decode([Entry].self, from: $0) } ?? []
    }
    func add(_ k: Kind, _ text: String) {
        entries.insert(Entry(time: Date(), kind: k, text: text), at: 0)
        if entries.count > 30 { entries.removeLast(entries.count - 30) }
        if let d = try? JSONEncoder().encode(entries) { UserDefaults.standard.set(d, forKey: Self.key) }
    }
}

/// Uitleg van de dubbeltik-bediening plus het tiklogboek.
struct BandControlView: View {
    @ObservedObject private var log = BandTapLog.shared

    var body: some View {
        List {
            Section {
                rule("1×", "Starten", "Dubbeltik. De band trilt 1×. Wacht 3 s en tik binnen 15 s nog een keer dubbel: na 3 s trilt de band 2× en de activiteit loopt.")
                rule("3×", "Stoppen", "Eén dubbeltik terwijl een activiteit loopt. De band trilt 3×. Korter dan 2 min, of korter dan 15 min zonder verhoogde hartslag: dan wordt hij niet opgeslagen (per ongeluk gestart).")
                rule("⏰", "Wekker", "In de eerste minuut nadat de wekker afgaat zet een dubbeltik alleen de wekker uit. Er start niets.")
                rule("👏", "Klappen", "Tikken binnen 3 s na elkaar (klappen, stoten) tellen niet: er start of stopt niets tot het 10 s stil is.")
                rule("–", "Geen trilling", "Dan is de tik niet geteld. Tik gewoon nog een keer. Wacht na een trilling 1 s.")
            } header: { Text("Zo werkt dubbeltikken") } footer: {
                Text("Tik stevig twee keer kort op de band. De app moet met de band verbonden zijn (ook op de achtergrond).")
            }
            Section {
                if log.entries.isEmpty {
                    Text("Nog geen tikken gezien.").foregroundStyle(Theme.muted)
                }
                ForEach(log.entries) { e in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(SleepAlarm.clock(e.time, seconds: true)).font(.caption.monospacedDigit()).foregroundStyle(Theme.muted)
                        Image(systemName: icon(e.kind)).foregroundStyle(color(e.kind))
                        Text(e.text).font(.callout)
                    }
                }
            } header: { Text("Tiklogboek") } footer: {
                Text("Elke dubbeltik die de app ziet, met wat ermee gebeurde. Staat een tik hier niet, dan heeft de app hem niet ontvangen.")
            }
        }
        .navigationTitle("Bandbediening")
    }

    private func rule(_ badge: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(badge).font(.headline.monospacedDigit()).frame(width: 32).foregroundStyle(Theme.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(text).font(.callout).foregroundStyle(Theme.muted)
            }
        }
    }
    private func icon(_ k: BandTapLog.Kind) -> String {
        switch k {
        case .counted: return "1.circle"
        case .started: return "play.circle"
        case .stopped: return "stop.circle"
        case .alarm: return "alarm"
        case .ignored: return "xmark.circle"
        }
    }
    private func color(_ k: BandTapLog.Kind) -> Color {
        switch k {
        case .ignored: return Theme.muted
        default: return Theme.accent
        }
    }
}
