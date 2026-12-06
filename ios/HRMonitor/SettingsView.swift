import SwiftUI

/// Instellingen (tandwiel op het tabblad Live): updates en de ontwikkelaarsopties.
/// Met de ontwikkelaarsopties aan verschijnen de Verkenner, de opnames en de opnameknop;
/// de gewone gebruiker hoeft die ruwe data nooit te zien.
struct SettingsView: View {
    static let devKey = "settings.devMode"
    @AppStorage(SettingsView.devKey) private var devMode = false
    @AppStorage(Recorder.alwaysOffKey) private var alwaysOff = false
    @AppStorage(ActivityStore.autoDetectOffKey) private var autoDetectOff = false
    @AppStorage(ActivityStore.summaryOffKey) private var summaryOff = false
    @AppStorage(BLEManager.lowBatteryOffKey) private var lowBatteryOff = false
    @AppStorage(BLEManager.fitOffKey) private var fitOff = false
    @AppStorage(AppServices.battery5BuzzOffKey) private var battery5Off = false
    @AppStorage(AppServices.tapActivityKey) private var tapActivity = true
    @AppStorage(BandMetricsCard.spo2Key) private var showSpo2 = true
    @AppStorage(BandMetricsCard.skinKey) private var showSkin = true
    @AppStorage(BandMetricsCard.respKey) private var showResp = true
    @AppStorage(HrrCard.key) private var showHrr = true
    @AppStorage(Vo2Card.key) private var showVo2 = true
    @AppStorage(SignalsCard.key) private var showSignals = true
    @AppStorage(InactivityCard.key) private var showInactivity = true
    @EnvironmentObject var rec: Recorder
    @EnvironmentObject var raw: RawLogger
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var acts: ActivityStore
    @AppStorage(BLEManager.selfSyncKey) private var selfSync = false
    @AppStorage(ScreenMonitor.morningKey) private var morning = true
    @AppStorage(ScreenMonitor.morningStartKey) private var morningStart = 5.0
    @AppStorage(ScreenMonitor.enabledKey) private var screenAsWake = true
    @EnvironmentObject var screen: ScreenMonitor
    @State private var exporting = false
    @State private var share: WeekShare?
    @State private var failure: String?

    var body: some View {
        List {
            BandConnectionSection()
            Section {
                NavigationLink { UpdateView() } label: { Label("Update", systemImage: "arrow.down.circle") }
            }
            Section {
                Toggle("Whoop-app vervangen", isOn: $selfSync).tint(Theme.accent)
                if selfSync {
                    Button { ble.syncNow() } label: { Label("Nu synchroniseren", systemImage: "arrow.triangle.2.circlepath") }
                        .disabled(ble.state != .connected || ble.syncing)
                    if let s = ble.syncStatus { Text(s).font(.footnote).foregroundStyle(Theme.muted) }
                    if let d = ble.lastSyncComplete {
                        Text("Laatst klaar: \(d.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: DV.nl)))").font(.footnote).foregroundStyle(Theme.muted)
                    }
                }
            } header: { Text("Synchronisatie") }
            Section {
                Toggle("Ochtendmelding", isOn: $morning).tint(Theme.accent)
                    .onChange(of: morning) { _, on in if on { MorningBrief.requestPermission() } }
                if morning {
                    Stepper("Vanaf \(Self.clock(morningStart))", value: $morningStart, in: 3...11, step: 0.5)
                    Button { MorningBrief.send(services: AppServices.shared) } label: { Label("Nu proberen", systemImage: "bell") }
                }
                Toggle("Telefoon aan = wakker", isOn: $screenAsWake).tint(Theme.accent)
                if devMode {
                    let tonight = screen.allSpans.filter { $0.end > Date().timeIntervalSince1970 - 86400 }
                    Text("Scherm nu \(screen.screenOn ? "aan" : "uit") · afgelopen 24 u \(tonight.count)× aan, \(tonight.filter(\.unlocked).count)× ontgrendeld")
                        .font(.footnote).foregroundStyle(Theme.muted)
                }
            } header: { Text("Slaap en ochtend") }
            Section {
                Button {
                    exporting = true
                    DispatchQueue.global(qos: .userInitiated).async {
                        let r = Result { try BandLog.exportWeek() }
                        DispatchQueue.main.async {
                            exporting = false
                            switch r {
                            case .success(let urls): share = WeekShare(urls: urls)
                            case .failure(let e): failure = e.localizedDescription
                            }
                        }
                    }
                } label: {
                    HStack {
                        Label("Laatste week delen", systemImage: "square.and.arrow.up")
                        if exporting { Spacer(); ProgressView() }
                    }
                }.disabled(exporting)
            } header: { Text("Bandgegevens") }
            InsightSettingsSection()
            DisplaySettingsSection()
            Section {
                Toggle("GPS automatisch aan", isOn: $acts.autoGps).tint(Theme.accent)
            } header: { Text("Activiteiten") }
            Section {
                Toggle("Zuurstof (SpO2)", isOn: $showSpo2).tint(Theme.accent)
                Toggle("Huidtemperatuur", isOn: $showSkin).tint(Theme.accent)
                Toggle("Ademfrequentie", isOn: $showResp).tint(Theme.accent)
                Toggle("Herstel na inspanning", isOn: $showHrr).tint(Theme.accent)
                Toggle("VO₂max (geschat)", isOn: $showVo2).tint(Theme.accent)
                Toggle("Lichaamssignalen (ziekte)", isOn: $showSignals).tint(Theme.accent)
                Toggle("Inactiviteit", isOn: $showInactivity).tint(Theme.accent)
            } header: { Text("Band-functies op Gezondheid") }
            Section {
                Toggle("Activiteiten automatisch herkennen", isOn: Binding(get: { !autoDetectOff }, set: { autoDetectOff = !$0 })).tint(Theme.accent)
                Toggle("Dubbeltik op band start/stopt activiteit", isOn: $tapActivity).tint(Theme.accent)
                NavigationLink { BandControlView() } label: { Label("Bandbediening: zo werkt dubbeltikken", systemImage: "hand.tap") }
                Toggle("Samenvatting na activiteit", isOn: Binding(get: { !summaryOff }, set: { summaryOff = !$0 })).tint(Theme.accent)
                Toggle("Melding bij bandbatterij 10%", isOn: Binding(get: { !lowBatteryOff }, set: { lowBatteryOff = !$0 })).tint(Theme.accent)
                Toggle("Melding als de band niet goed zit", isOn: Binding(get: { !fitOff }, set: { fitOff = !$0 })).tint(Theme.accent)
                Toggle("Band trilt 3× bij 5% batterij", isOn: Binding(get: { !battery5Off }, set: { battery5Off = !$0 })).tint(Theme.accent)
            }
            Section {
                Toggle("Altijd alles opnemen", isOn: Binding(get: { !alwaysOff }, set: { on in
                    alwaysOff = !on
                    if !on { rec.stop(); raw.stop() }
                })).tint(Theme.accent)
            }
            Section {
                Toggle("Ontwikkelaarsopties", isOn: $devMode).tint(Theme.accent)
                if devMode {
                    NavigationLink { ExplorerView() } label: { Label("Verkenner (BLE-data en commando's)", systemImage: "antenna.radiowaves.left.and.right") }
                    NavigationLink { FilesView() } label: { Label("Opnames (CSV-bestanden)", systemImage: "folder") }
                    NavigationLink { LedTestView() } label: { Label("LED-lampje testen", systemImage: "lightbulb") }
                }
            }
            BackupSection()
            if !devMode && alwaysOff && (rec.isRecording || raw.isRecording) {
                Section {
                    if rec.isRecording { Button("Stop hartslagopname", role: .destructive) { alwaysOff = true; rec.stop() } }
                    if raw.isRecording { Button("Stop ruwe opname", role: .destructive) { alwaysOff = true; raw.stop() } }
                } footer: { Text("Er loopt nog een opname op de achtergrond.") }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("Instellingen")
        .sheet(item: $share) { ShareSheet(items: $0.urls) }
        .alert("Delen mislukt", isPresented: .init(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") {}
        } message: { Text(failure ?? "") }
    }

    static func clock(_ h: Double) -> String { String(format: "%02d:%02d", Int(h), Int((h - Double(Int(h))) * 60)) }
}
struct WeekShare: Identifiable { let id = UUID(); let urls: [URL] }
