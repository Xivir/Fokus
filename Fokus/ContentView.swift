import SwiftUI
import WebKit

enum Theme {
    static let bg = Color.black
    static let card = Color(white: 0.11)
    static let cardHigh = Color(white: 0.16)
    static let stroke = Color.white.opacity(0.07)
    static let accent = Color(red: 0.36, green: 0.89, blue: 0.56)
}

struct ContentView: View {
    @EnvironmentObject private var settings: FilterSettings
    @EnvironmentObject private var tracker: TimeTracker
    @EnvironmentObject private var router: Router
    @Environment(\.scenePhase) private var phase
    @AppStorage("onboarded") private var onboarded = false

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Group {
            if onboarded {
                HomeView()
            } else {
                OnboardingView { withAnimation(.easeInOut) { onboarded = true } }
            }
        }
        .fullScreenCover(item: $router.openSite) { site in
            BrowserView(site: site)
                .environmentObject(settings)
                .environmentObject(tracker)
                .environmentObject(router)
        }
        .onReceive(timer) { _ in
            if phase == .active, let site = router.openSite, !tracker.limitReached(settings.filters) {
                tracker.tick(site)
            }
        }
        .tint(Theme.accent)
        .preferredColorScheme(.dark)
    }
}

// MARK: - Startsida

struct HomeView: View {
    @EnvironmentObject private var settings: FilterSettings
    @EnvironmentObject private var tracker: TimeTracker
    @EnvironmentObject private var router: Router
    @State private var showSettings = false
    @State private var link = ""
    @State private var badLink = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                todayCard
                linkField
                Text("Dina appar")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .padding(.top, 6)
                ForEach(Site.allCases) { site in
                    SiteCard(site: site) { router.open(site) }
                }
                Text("Reels, Shorts och flöden är dolda.\nDM, profiler och det vänner skickar finns kvar.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 10)
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.bg.ignoresSafeArea())
        .sheet(isPresented: $showSettings) { SettingsView() }
        .alert("Fungerar bara med Instagram- och YouTube-länkar", isPresented: $badLink) {
            Button("OK", role: .cancel) {}
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            LogoMark().frame(width: 32, height: 32)
            Text("Fokus").font(.system(size: 30, weight: .bold, design: .rounded))
            Spacer()
            CircleButton(symbol: "slider.horizontal.3") { showSettings = true }
        }
    }

    private var todayCard: some View {
        let total = tracker.totalSeconds
        let limit = settings.filters.dailyLimitMinutes
        let progress = limit > 0 ? Double(total) / Double(limit * 60) : 0
        return HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Idag").font(.subheadline).foregroundStyle(.secondary)
                Text(TimeFormat.long(total))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(limit > 0 ? "av din gräns på \(limit) min" : "Ingen daglig gräns")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            ProgressRing(progress: progress, label: limit > 0 ? "\(min(Int(progress * 100), 100))%" : "∞")
                .frame(width: 74, height: 74)
        }
        .padding(20)
        .cardStyle(radius: 26)
    }

    private var linkField: some View {
        HStack(spacing: 10) {
            Image(systemName: "link").foregroundStyle(.secondary)
            TextField("Öppna en länk i Fokus", text: $link)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .submitLabel(.go)
                .onSubmit(openLink)
            if link.isEmpty {
                PasteButton(payloadType: String.self) { items in
                    guard let s = items.first else { return }
                    Task { @MainActor in
                        link = s
                        openLink()
                    }
                }
                .labelStyle(.titleOnly)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
            } else {
                Button(action: openLink) {
                    Image(systemName: "arrow.right.circle.fill").font(.title2)
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
        .cardStyle(radius: 18)
    }

    private func openLink() {
        let s = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return }
        if let url = URL(string: s.hasPrefix("http") ? s : "https://" + s), router.open(url) {
            link = ""
        } else {
            badLink = true
        }
    }
}

struct SiteCard: View {
    let site: Site
    let action: () -> Void
    @EnvironmentObject private var settings: FilterSettings
    @EnvironmentObject private var tracker: TimeTracker

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(site.gradient)
                    .frame(width: 58, height: 58)
                    .overlay(
                        Image(systemName: site.symbol)
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(.white)
                    )
                VStack(alignment: .leading, spacing: 4) {
                    Text(site.title).font(.headline)
                    Text(site.tagline).font(.subheadline).foregroundStyle(.secondary)
                    Label("\(site.activeFilters(settings.filters)) skydd på", systemImage: "checkmark.shield.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(TimeFormat.long(tracker.seconds(site)))
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                    Text("idag").font(.caption).foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .foregroundStyle(.primary)
            .padding(16)
            .cardStyle(radius: 22)
        }
        .buttonStyle(PressStyle())
    }
}

// MARK: - Webbläsaren

struct BrowserView: View {
    let site: Site
    @EnvironmentObject private var settings: FilterSettings
    @EnvironmentObject private var tracker: TimeTracker
    @EnvironmentObject private var router: Router

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                HStack {
                    CircleButton(symbol: "chevron.down", size: 36) { router.openSite = nil }
                    Spacer()
                    HStack(spacing: 6) {
                        Image(systemName: "timer").font(.caption.weight(.bold))
                        Text(TimeFormat.clock(tracker.seconds(site))).monospacedDigit()
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(Theme.card, in: Capsule())
                }
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundStyle(Theme.accent)
                        .font(.caption)
                    Text(site.title).font(.subheadline.weight(.semibold))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)

            WebView(site: site, filters: settings.filters, pendingURL: $router.pending[site])
        }
        .background(Theme.bg.ignoresSafeArea())
        .overlay {
            if tracker.limitReached(settings.filters) {
                LimitView(more: { tracker.bonusSeconds += 5 * 60 },
                          close: { router.openSite = nil })
                    .transition(.opacity)
            }
        }
    }
}

struct LimitView: View {
    let more: () -> Void
    let close: () -> Void

    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "hourglass.bottomhalf.filled")
                    .font(.system(size: 52))
                    .foregroundStyle(Theme.accent)
                    .padding(.bottom, 6)
                Text("Dagens tid är slut").font(.title2.bold())
                Text("Bra jobbat. Du har nått din dagliga gräns.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button(action: close) {
                    Text("Stäng").font(.headline).frame(maxWidth: .infinity).frame(height: 52)
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(.black)
                .padding(.top, 10)
                Button("5 minuter till", action: more)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(32)
        }
    }
}

// MARK: - Välkomstskärm

struct OnboardingView: View {
    let done: () -> Void
    @State private var page = 0

    private let pages: [(icon: String?, title: String, text: String)] = [
        (nil, "Sociala medier på dina villkor",
         "Fokus döljer Reels, Shorts och flöden som är byggda för att få dig att fastna."),
        ("checkmark.shield.fill", "Det viktiga finns kvar",
         "DM, profiler du söker upp och det dina vänner skickar till dig."),
        ("hourglass", "Ha koll på tiden",
         "Se hur länge du använt varje app idag och sätt en daglig gräns."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    VStack(spacing: 22) {
                        Spacer()
                        Group {
                            if let icon = pages[i].icon {
                                Image(systemName: icon)
                                    .font(.system(size: 64, weight: .semibold))
                                    .foregroundStyle(Theme.accent)
                            } else {
                                LogoMark()
                            }
                        }
                        .frame(width: 96, height: 96)
                        Text(pages[i].title)
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .multilineTextAlignment(.center)
                        Text(pages[i].text)
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Spacer()
                        Spacer()
                    }
                    .padding(.horizontal, 32)
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))

            Button {
                if page < pages.count - 1 { withAnimation { page += 1 } } else { done() }
            } label: {
                Text(page < pages.count - 1 ? "Fortsätt" : "Kom igång")
                    .font(.headline)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .background(Theme.bg.ignoresSafeArea())
    }
}

// MARK: - Inställningar

struct SettingsView: View {
    @EnvironmentObject private var settings: FilterSettings
    @EnvironmentObject private var tracker: TimeTracker
    @Environment(\.dismiss) private var dismiss
    @State private var loggedOut = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        LogoMark().frame(width: 44, height: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Fokus").font(.title3.bold())
                            Text("Idag: \(TimeFormat.long(tracker.totalSeconds))")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("Instagram") {
                    Toggle("Dölj Reels", isOn: $settings.filters.igReels)
                    Toggle("Bara de jag följer (inte För dig)", isOn: $settings.filters.igFollowing)
                    Toggle("En reel i taget (ingen swipe)", isOn: $settings.filters.igSingleReel)
                    Toggle("Explore blir bara sök", isOn: $settings.filters.igExplore)
                    Toggle("Dölj sponsrat och föreslaget", isOn: $settings.filters.igSuggested)
                    Toggle("Dölj stories", isOn: $settings.filters.igStories)
                    Toggle("Dölj hela flödet (DM-läge)", isOn: $settings.filters.igFeed)
                    Toggle("Dölj \"Använd appen\"-bannern", isOn: $settings.filters.igAppBanner)
                }

                Section("YouTube") {
                    Toggle("Dölj Shorts", isOn: $settings.filters.ytShorts)
                    Toggle("Dölj startflödet", isOn: $settings.filters.ytHome)
                    Toggle("Dölj förslag under videon", isOn: $settings.filters.ytRelated)
                    Toggle("Dölj kommentarer", isOn: $settings.filters.ytComments)
                }

                Section {
                    Stepper(value: $settings.filters.dailyLimitMinutes, in: 0...240, step: 5) {
                        Text(settings.filters.dailyLimitMinutes == 0
                             ? "Daglig gräns: av"
                             : "Daglig gräns: \(settings.filters.dailyLimitMinutes) min")
                    }
                } header: {
                    Text("Tid")
                } footer: {
                    Text("Gäller sammanlagd tid i Instagram och YouTube i Fokus.")
                }

                Section {
                    Button("Logga ut från alla konton", role: .destructive) {
                        WKWebsiteDataStore.default().removeData(
                            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
                            modifiedSince: .distantPast
                        ) { loggedOut = true }
                    }
                } footer: {
                    Text(loggedOut
                         ? "Utloggad. Starta om appen."
                         : "Inloggningen sparas bara på den här telefonen. Inget skickas någonstans.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Inställningar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Klar") { dismiss() }.fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Små komponenter

/// Fokus-loggan: en öppen ring med en punkt i mitten.
struct LogoMark: View {
    var color: Color = .white

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                Circle()
                    .trim(from: 0.1, to: 0.9)
                    .stroke(color, style: StrokeStyle(lineWidth: s * 0.14, lineCap: .round))
                    .rotationEffect(.degrees(-45))
                    .padding(s * 0.07)
                Circle()
                    .fill(color)
                    .frame(width: s * 0.3, height: s * 0.3)
            }
            .frame(width: s, height: s)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

struct ProgressRing: View {
    let progress: Double
    let label: String

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.1), lineWidth: 8)
            Circle()
                .trim(from: 0, to: min(progress, 1))
                .stroke(progress >= 1 ? Color.red : Theme.accent,
                        style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(label).font(.subheadline.weight(.bold)).monospacedDigit()
        }
        .animation(.easeOut(duration: 0.4), value: progress)
    }
}

struct CircleButton: View {
    let symbol: String
    var size: CGFloat = 40
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: size, height: size)
                .background(Theme.card, in: Circle())
        }
        .buttonStyle(PressStyle())
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

extension View {
    func cardStyle(radius: CGFloat) -> some View {
        background(Theme.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Theme.stroke))
    }
}
