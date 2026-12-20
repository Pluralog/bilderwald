import SwiftUI

/// Parental gate first, then the parents' area.
struct ParentsArea: View {
    let onClose: () -> Void
    #if DEBUG
    @State private var unlocked = UserDefaults.standard.bool(forKey: "demoUnlocked")
    #else
    @State private var unlocked = false
    #endif

    var body: some View {
        if unlocked {
            ParentsView(onClose: onClose)
        } else {
            ParentalGate(onSuccess: { unlocked = true }, onCancel: onClose)
        }
    }
}

/// Settings and information for adults. Standard iOS controls, so VoiceOver and Dynamic Type work as usual.
struct ParentsView: View {
    @Environment(ContentStore.self) private var content
    @Environment(PlayTimeLimit.self) private var playTime
    @Environment(Narrator.self) private var narrator

    let onClose: () -> Void

    var body: some View {
        @Bindable var playTime = playTime
        @Bindable var narrator = narrator
        NavigationStack {
            Form {
                Section {
                    Picker("Spielzeit pro Tag", selection: $playTime.limitMinutes) {
                        ForEach(PlayTimeLimit.minuteOptions, id: \.self) { minutes in
                            Text("\(minutes) Minuten").tag(minutes)
                        }
                    }
                    LabeledContent("Heute gespielt") {
                        Text("\(playTime.minutesPlayed) Minuten")
                    }
                    if playTime.isExpired {
                        Button("\(PlayTimeLimit.extensionMinutes) Minuten verlängern") { playTime.extend() }
                    }
                    Button("Heutige Spielzeit zurücksetzen") { playTime.resetToday() }
                } header: {
                    Text("Spielzeit")
                } footer: {
                    Text("Ist die Zeit um, wird es im Wald Nacht und die Tiere schlafen ein. Gezählt wird nur, solange die App geöffnet ist.")
                }

                Section {
                    Toggle("Tiere vorlesen", isOn: $narrator.isEnabled)
                } header: {
                    Text("Sprecherstimme")
                } footer: {
                    Text("Nach einem Puzzle hören die Kinder einen kurzen Satz zum Tier, beim Antippen des Fotos einen längeren Text. Im Aufdeckspiel wird der Name des Tieres genannt. Die Stimme ist KI-generiert.")
                }

                Section {
                    Picker("Sprache", selection: languageSelection) {
                        Text("Wie auf dem Gerät").tag(String?.none)
                        ForEach(AppLanguage.available, id: \.self) { code in
                            Text(verbatim: AppLanguage.displayName(code)).tag(Optional(code))
                        }
                    }
                } footer: {
                    Text("Gilt für Texte und Sprecherstimme.")
                }

                Section("Informationen") {
                    if let info = content.parentInfo {
                        NavigationLink("Tipps fürs gemeinsame Spielen") {
                            TipsView(tips: info.tips.items)
                        }
                        NavigationLink("Über \(info.organization.name.text)") {
                            OrganizationView(organization: info.organization)
                        }
                    }
                    NavigationLink("Bild- und Tonnachweise") { CreditsView() }
                    if let info = content.parentInfo {
                        NavigationLink("Datenschutz") { InfoTextView(title: "Datenschutz", text: info.privacy.text) }
                        NavigationLink("Impressum") { InfoTextView(title: "Impressum", text: info.imprint.text) }
                    }
                }

                Section {
                    LabeledContent("Version", value: Self.version)
                }
            }
            .navigationTitle("Für Eltern")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig", action: onClose)
                }
            }
        }
        .tint(Palette.moss)
    }

    private var languageSelection: Binding<String?> {
        Binding(get: { AppLanguage.shared.override }, set: { AppLanguage.shared.override = $0 })
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }
}

/// Photo credits generated from `animals.json`, as the CC licenses require.
struct CreditsView: View {
    @Environment(ContentStore.self) private var content

    var body: some View {
        List {
            Section {
                ForEach(content.animals) { animal in
                    CreditRow(animal: animal)
                }
            } footer: {
                Text("Die Fotos stammen von Wikimedia Commons und stehen unter den genannten Creative-Commons-Lizenzen. Bearbeitungen von Fotos unter CC BY-SA stehen ebenfalls unter CC BY-SA.")
            }
            Section("Gestaltung") {
                Text("App-Icon, Wortmarke und gezeichnete Waldszenen: eigene Gestaltung für Bilderwald.")
            }
            Section("Sprecherstimme") {
                Text("Die Sprecherstimme ist mit künstlicher Intelligenz erzeugt: Stimme „Tilly Bramble“ von ElevenLabs, erstellt mit Magnific. Die Texte wurden für Bilderwald geschrieben.")
            }
        }
        .navigationTitle("Bild- und Tonnachweise")
    }
}

private struct CreditRow: View {
    let animal: Animal

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            thumbnail
            VStack(alignment: .leading, spacing: 4) {
                Text(animal.displayName).font(.headline)
                Text(verbatim: animal.scientificName).font(.subheadline).italic().foregroundStyle(.secondary)
                Text("Foto: \(animal.photo.author)")
                // The photo leads to its file page on Wikimedia Commons; only the license leads to the license text.
                if let url = animal.photo.sourceURL {
                    Link(destination: url) {
                        Text("„\(animal.photo.title)“ auf Wikimedia Commons")
                            .multilineTextAlignment(.leading)
                    }
                }
                if let url = animal.photo.licenseURL {
                    Link(destination: url) {
                        Text("Lizenz: \(animal.photo.license)")
                    }
                } else {
                    Text("Lizenz: \(animal.photo.license)")
                }
                Text("Änderung: \(animal.photo.changes.text)").foregroundStyle(.secondary)
            }
            .font(.subheadline)
        }
        .padding(.vertical, 4)
        // Each link opens on its own instead of the whole row acting as one button.
        .buttonStyle(.borderless)
    }

    @ViewBuilder
    private var thumbnail: some View {
        let image = PhotoView(photo: animal.photo, aspectRatio: 1, maxPixelSize: 200)
            .frame(width: 64, height: 64)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        if let url = animal.photo.sourceURL {
            Link(destination: url) { image }
                .accessibilityLabel(Text("„\(animal.photo.title)“ auf Wikimedia Commons"))
        } else {
            image.accessibilityHidden(true)
        }
    }
}

private struct TipsView: View {
    let tips: [String]

    var body: some View {
        List(tips, id: \.self) { tip in
            Label { Text(verbatim: tip) } icon: { Image(systemName: "leaf.fill").foregroundStyle(Palette.moss) }
        }
        .navigationTitle("Tipps")
    }
}

private struct OrganizationView: View {
    let organization: ParentInfo.Organization

    var body: some View {
        List {
            Section {
                Text(verbatim: organization.about.text)
            }
            Section("Kontakt") {
                if let contact = organization.contact {
                    Text(verbatim: contact)
                }
                if let url = URL(string: "mailto:\(organization.email)") {
                    Link(organization.email, destination: url)
                }
                if let website = organization.website, let url = URL(string: website) {
                    Link(website, destination: url)
                }
            }
        }
        .navigationTitle(Text("Über \(organization.name.text)"))
    }
}

struct InfoTextView: View {
    let title: LocalizedStringKey
    let text: String

    var body: some View {
        ScrollView {
            Text(verbatim: text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .navigationTitle(title)
    }
}
