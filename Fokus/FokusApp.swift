import SwiftUI

@main
struct FokusApp: App {
    @StateObject private var settings = FilterSettings()
    @StateObject private var tracker = TimeTracker()
    @StateObject private var router = Router()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(settings)
                .environmentObject(tracker)
                .environmentObject(router)
                .onOpenURL { router.handle($0) }
        }
    }
}

// MARK: - Sajter

enum Site: String, CaseIterable, Identifiable {
    case instagram, youtube

    var id: String { rawValue }
    var title: String { self == .instagram ? "Instagram" : "YouTube" }
    var symbol: String { self == .instagram ? "camera" : "play.fill" }
    var tagline: String { self == .instagram ? "Utan Reels och Explore" : "Utan Shorts och startflöde" }
    var home: URL {
        URL(string: self == .instagram ? "https://www.instagram.com/" : "https://m.youtube.com/")!
    }

    var gradient: LinearGradient {
        switch self {
        case .instagram:
            return LinearGradient(colors: [Color(red: 0.99, green: 0.75, blue: 0.27),
                                           Color(red: 0.94, green: 0.22, blue: 0.47),
                                           Color(red: 0.55, green: 0.24, blue: 0.88)],
                                  startPoint: .bottomLeading, endPoint: .topTrailing)
        case .youtube:
            return LinearGradient(colors: [Color(red: 1.0, green: 0.25, blue: 0.22),
                                           Color(red: 0.80, green: 0.02, blue: 0.05)],
                                  startPoint: .top, endPoint: .bottom)
        }
    }

    /// Hur många skydd som är påslagna för sajten.
    func activeFilters(_ f: Filters) -> Int {
        switch self {
        case .instagram:
            return [f.igReels, f.igExplore, f.igFeed, f.igStories, f.igSuggested, f.igSingleReel, f.igFollowing].filter { $0 }.count
        case .youtube:
            return [f.ytShorts, f.ytHome, f.ytRelated, f.ytComments].filter { $0 }.count
        }
    }

    static func from(host: String) -> Site? {
        if host == "instagram.com" || host.hasSuffix(".instagram.com") { return .instagram }
        if host == "youtube.com" || host.hasSuffix(".youtube.com") || host == "youtu.be" { return .youtube }
        return nil
    }
}

// MARK: - Navigering och länkar (fokus://open?u=<länk>)

@MainActor
final class Router: ObservableObject {
    @Published var openSite: Site?
    @Published var pending: [Site: URL] = [:]

    func open(_ site: Site) { openSite = site }

    /// Öppnar en Instagram- eller YouTube-länk. Returnerar false för andra länkar.
    @discardableResult
    func open(_ url: URL) -> Bool {
        guard let host = url.host, let site = Site.from(host: host) else { return false }
        var target = url
        if host == "youtu.be" {
            let id = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            target = URL(string: "https://m.youtube.com/watch?v=\(id)") ?? site.home
        }
        pending[site] = target
        openSite = site
        return true
    }

    func handle(_ url: URL) {
        guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let raw = comps.queryItems?.first(where: { $0.name == "u" })?.value,
              let target = URL(string: raw) else { return }
        open(target)
    }
}

// MARK: - Inställningar

struct Filters: Codable, Equatable {
    var igReels = true
    var igExplore = true
    var igFeed = false
    var igStories = false
    var igSuggested = true
    var igFollowing = true
    var igAppBanner = true
    var igSingleReel = true
    var ytShorts = true
    var ytHome = true
    var ytRelated = false
    var ytComments = false
    var dailyLimitMinutes = 0 // 0 = ingen gräns

    var json: String {
        guard let data = try? JSONEncoder().encode(self),
              let s = String(data: data, encoding: .utf8) else { return "{}" }
        return s
    }
}

@MainActor
final class FilterSettings: ObservableObject {
    @Published var filters: Filters {
        didSet {
            if let data = try? JSONEncoder().encode(filters) {
                UserDefaults.standard.set(data, forKey: "filters")
            }
        }
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: "filters"),
           let saved = try? JSONDecoder().decode(Filters.self, from: data) {
            filters = saved
        } else {
            filters = Filters()
        }
    }
}

// MARK: - Tid per dag

@MainActor
final class TimeTracker: ObservableObject {
    @Published private(set) var log: [String: Int]
    @Published var bonusSeconds = 0
    private var day: String

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    static func today() -> String { formatter.string(from: Date()) }

    init() {
        let d = Self.today()
        day = d
        log = UserDefaults.standard.dictionary(forKey: "time-" + d) as? [String: Int] ?? [:]
    }

    func tick(_ site: Site) {
        let d = Self.today()
        if d != day {
            day = d
            log = [:]
            bonusSeconds = 0
        }
        log[site.rawValue, default: 0] += 1
        if log[site.rawValue, default: 0] % 5 == 0 {
            UserDefaults.standard.set(log, forKey: "time-" + d)
        }
    }

    var totalSeconds: Int { log.values.reduce(0, +) }
    func seconds(_ site: Site) -> Int { log[site.rawValue, default: 0] }

    func limitReached(_ f: Filters) -> Bool {
        f.dailyLimitMinutes > 0 && totalSeconds >= f.dailyLimitMinutes * 60 + bonusSeconds
    }
}

enum TimeFormat {
    static func long(_ s: Int) -> String {
        let m = s / 60
        if m < 60 { return "\(m) min" }
        return "\(m / 60) h \(m % 60) min"
    }
    static func clock(_ s: Int) -> String { String(format: "%d:%02d", s / 60, s % 60) }
}
