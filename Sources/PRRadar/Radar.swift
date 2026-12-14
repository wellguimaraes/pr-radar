import AppKit
import RadarCore
import UserNotifications

struct Inbox: Codable {
    var watches: [Watch] = []
    var activity: [Activity] = []
    var unread: Set<String> = []

    mutating func receive(_ events: [Activity]) {
        unread.formUnion(events.map(\.id))
        activity = Array((events + activity).sorted { $0.date > $1.date }.prefix(100))
        unread.formIntersection(activity.map(\.id))
    }
}

@MainActor
final class Radar: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    private let github = GitHub()
    private let center = UNUserNotificationCenter.current()
    private static let key = "inbox.v1"
    @Published private(set) var inbox = Inbox() {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(inbox), forKey: Self.key) }
    }
    @Published var input = ""
    @Published var addingError: String?
    @Published private(set) var errors: [String: String] = [:]
    @Published private(set) var busy = false
    @Published private(set) var muted = false

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(Inbox.self, from: data) {
            inbox = saved
        }
        center.delegate = self
        Task {
            while !Task.isCancelled {
                await refresh()
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    func add() async {
        guard !busy else { return }
        busy = true
        addingError = nil
        let start = Date()
        do {
            let repo = try await github.resolve(input)
            if inbox.watches.contains(where: { $0.id == repo }) {
                addingError = "Already watching \(repo)."
            } else {
                inbox.watches.append(Watch(repository: repo, start: start))
                input = ""
                _ = try? await center.requestAuthorization(options: [.alert, .sound])
            }
        } catch { addingError = error.localizedDescription }
        busy = false
        if addingError == nil { await refresh() }
    }

    func remove(_ repo: String) {
        guard !busy else { return }
        var next = inbox
        next.watches.removeAll { $0.id == repo }
        next.activity.removeAll { $0.repository == repo }
        next.unread.formIntersection(next.activity.map(\.id))
        errors[repo] = nil
        inbox = next
    }

    func refresh() async {
        guard !busy, !inbox.watches.isEmpty else { return }
        busy = true
        defer { busy = false }
        muted = await center.notificationSettings().authorizationStatus == .denied
        for index in inbox.watches.indices {
            let start = Date()
            let watch = inbox.watches[index]
            do {
                let events = try await github.scan(watch)
                var next = inbox
                let fresh = next.watches[index].accept(events, checkedAt: start)
                next.receive(fresh)
                inbox = next
                errors[watch.id] = nil
                for event in fresh {
                    let content = UNMutableNotificationContent()
                    content.title = "\(event.kind.rawValue) · @\(event.actor)"
                    content.subtitle = "\(event.repository) #\(event.number)"
                    content.body = event.title
                    content.sound = .default
                    content.userInfo = ["url": event.url.absoluteString]
                    try? await center.add(UNNotificationRequest(identifier: event.id, content: content, trigger: nil))
                }
            } catch { errors[watch.id] = error.localizedDescription }
        }
    }

    func markAllRead() { inbox.unread.removeAll() }

    func open(_ id: String, url: URL) {
        guard url.scheme == "https", url.host == "github.com" else { return }
        inbox.unread.remove(id)
        NSWorkspace.shared.open(url)
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse) async {
        let request = response.notification.request
        if let string = request.content.userInfo["url"] as? String, let url = URL(string: string) {
            await open(request.identifier, url: url)
        }
    }
}
