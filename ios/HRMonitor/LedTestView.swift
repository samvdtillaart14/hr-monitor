import SwiftUI
import WhoopScores

/// Testscherm (Dev options): kandidaat-commando's om het statuslampje van de Whoop 5.0 te laten reageren.
///
/// Onderzoek 6-12-2026 (noop-commandomatrix voor firmware 50.42, OpenStrap, appanalyse 5.80.2): de 5.0 heeft
/// géén commando om het lampje direct aan te zetten of een kleur te kiezen. De firmware stuurt het lampje zelf
/// (dubbeltik = batterij, opladen, koppelen). Het enige LED-commando is 149 SET_LED_ACCESSIBILITY (aan/uit,
/// blijft bewaard). Daarnaast testen we commando's waarbij de firmware het lampje misschien zelf laat oplichten.
/// Alleen deze vaste lijst kan worden verstuurd; nooit LED_DRIVE (39–44), firmware, flags of cmd 23.
struct LedTestView: View {
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var alarm: SleepAlarm
    @State private var log: [String] = []
    @State private var marks: [Int: Bool] = [:]
    /// Laatste status per kandidaat (verstuurd / antwoord van de band), zichtbaar onder de knop.
    @State private var status: [Int: String] = [:]
    @State private var lastSent: Int?

    struct Candidate: Identifiable {
        let id: Int
        let title: String
        let cmd: UInt8
        let body: () -> [UInt8]
        let hint: String
    }

    static let candidates: [Candidate] = [
        Candidate(id: 1, title: "LED-toegankelijkheid AAN (cmd 149)", cmd: 149, body: { [0x01, 0x01] },
                  hint: "Het enige LED-commando van de 5.0. Daarna dubbeltikken op de band: knippert het lampje anders dan normaal?"),
        Candidate(id: 2, title: "LED-toegankelijkheid UIT (cmd 149)", cmd: 149, body: { [0x01, 0x00] },
                  hint: "Terug naar normaal. Altijd na test 1 doen; dubbeltik opnieuw om te vergelijken."),
        Candidate(id: 3, title: "Korte trilling (cmd 19)", cmd: 19, body: { SleepPlanner.BandAlarm.hapticBody },
                  hint: "Kijk of het lampje meegaat met de trilling."),
        Candidate(id: 4, title: "Lange trilling, 4× (cmd 19)", cmd: 19, body: { [0x01, 0x2F, 0x98, 0x2F, 0x98, 0x2F, 0, 0, 0, 0, 0, 0x03] },
                  hint: "Langer, zodat je goed naar het lampje kunt kijken."),
        Candidate(id: 5, title: "Trillen stoppen (cmd 122)", cmd: 122, body: { [0x01] },
                  hint: "Stopt test 4. Kijk of het lampje kort oplicht."),
        Candidate(id: 6, title: "Wekker over 20 s (cmd 66, wekker 8)", cmd: 66,
                  body: { SleepPlanner.BandAlarm.setBody(unix: UInt32(Date().timeIntervalSince1970 + 20), variant: 0, alarmId: 8) },
                  hint: "Echte bandwekker op nummer 8 (Pulse gebruikt 1–7). Je echte wekker wordt een minuut later opnieuw gezet. Kijk of het lampje meedoet als hij afgaat; tik op de band om te stoppen."),
        Candidate(id: 7, title: "Batterij opvragen (cmd 26)", cmd: 26, body: { [0x00] },
                  hint: "Alleen lezen. Misschien toont de band dan het batterijlampje."),
        Candidate(id: 8, title: "Band om of af (cmd 84)", cmd: 84, body: { [0x01] },
                  hint: "Alleen lezen."),
        Candidate(id: 9, title: "Batterijpakket-info (cmd 151)", cmd: 151, body: { [0x01] },
                  hint: "Alleen lezen."),
        Candidate(id: 10, title: "Verbinding controleren (cmd 1)", cmd: 1, body: { [0x01] },
                  hint: "Alleen lezen."),
        Candidate(id: 11, title: "Hello (cmd 145)", cmd: 145, body: { [0x01] },
                  hint: "Alleen lezen; de Whoop-app stuurt dit bij verbinden."),
    ]

    var body: some View {
        List {
            Section {
                Text("Doe één knop tegelijk, kijk 10 seconden naar het lampje aan de zijkant en tik dan op 👍 (lampje reageerde) of 👎 (niets). Zet de band om je pols, behalve als een stap anders zegt.")
                    .font(.footnote).foregroundStyle(Theme.muted)
                if ble.state != .connected { Text("Band niet verbonden.").foregroundStyle(.red) }
            }
            Section {
                ForEach(Self.candidates) { c in
                    VStack(alignment: .leading, spacing: 6) {
                        // .borderless: anders vuurt een tik in de rij álle knoppen van die rij af (List-gedrag).
                        Button { send(c) } label: { Label("\(c.id). \(c.title)", systemImage: "paperplane").bold() }
                            .buttonStyle(.borderless)
                        Text(c.hint).font(.caption).foregroundStyle(Theme.muted)
                        if let st = status[c.id] { Text(st).font(.caption.monospaced()).foregroundStyle(Theme.accent) }
                        HStack {
                            Button("👍 Lampje") { marks[c.id] = true; log.insert("#\(c.id): lampje reageerde", at: 0) }
                                .buttonStyle(.borderless).padding(.horizontal, 10).padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.25)))
                                .tint(marks[c.id] == true ? .green : .gray)
                            Button("👎 Niets") { marks[c.id] = false; log.insert("#\(c.id): niets gezien", at: 0) }
                                .buttonStyle(.borderless).padding(.horizontal, 10).padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.25)))
                                .tint(marks[c.id] == false ? .red : .gray)
                        }
                    }.padding(.vertical, 4)
                }
            } header: { Text("Kandidaten") }
            Section {
                if log.isEmpty { Text("Nog niets verstuurd.").foregroundStyle(Theme.muted) }
                ForEach(Array(log.enumerated()), id: \.offset) { Text($0.element).font(.caption2.monospaced()) }
                if !log.isEmpty {
                    ShareLink(item: log.reversed().joined(separator: "\n")) { Label("Resultaat delen", systemImage: "square.and.arrow.up") }
                }
            } header: { Text("Logboek (stuur dit naar Claude)") }
        }
        .navigationTitle("LED-lampje testen").navigationBarTitleDisplayMode(.inline)
        .onAppear {
            ble.onAnyResponse = { cmd, res, body in
                guard Self.candidates.contains(where: { $0.cmd == cmd }) else { return }
                let hex = body.prefix(24).map { String(format: "%02x", $0) }.joined(separator: " ")
                let line = "← cmd \(cmd) \(SleepAlarm.resultText(res)) [\(hex)]"
                log.insert(line, at: 0)
                if let id = lastSent, Self.candidates.first(where: { $0.id == id })?.cmd == cmd { status[id] = line }
            }
        }
        .onDisappear { ble.onAnyResponse = nil }
    }

    private func send(_ c: Candidate) {
        let b = c.body()
        let e = c.cmd == 66 ? alarm.testAlarm(seconds: 20) : ble.sendWhoop(cmd: c.cmd, body: b)
        let hex = b.map { String(format: "%02x", $0) }.joined(separator: " ")
        lastSent = c.id
        status[c.id] = e.map { "✗ \($0)" } ?? "→ verstuurd, wacht op antwoord…"
        log.insert(e.map { "✗ #\(c.id) cmd \(c.cmd): \($0)" } ?? "→ #\(c.id) cmd \(c.cmd) [\(hex)]", at: 0)
    }
}
