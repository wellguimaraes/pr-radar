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
    private static let pullKey = "pullLists.v1"
    @Published private(set) var lists: [String: PullList] = [:] {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(lists), forKey: Self.pullKey) }
    }
    @Published private(set) var errors: [String: String] = [:]
    @Published private(set) var busy = false
    @Published private(set) var notificationWarning: String?
    @Published private(set) var notificationError: String?

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(Inbox.self, from: data) {
            inbox = saved
        }
        if let data = UserDefaults.standard.data(forKey: Self.pullKey),
           let saved = try? JSONDecoder().decode([String: PullList].self, from: data) {
            lists = saved.filter { repo, _ in inbox.watches.contains { $0.id == repo } }
        }
        center.delegate = self
        Task {
            while !Task.isCancelled {
                await refresh()
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    func save(_ selected: Set<String>) {
        guard !busy else { return }
        let previous = Set(inbox.watches.map(\.id))
        let additions = selected.subtracting(previous)
        var next = inbox
        next.watches.removeAll { !selected.contains($0.id) }
        next.watches += additions.sorted().map { Watch(repository: $0) }
        next.activity.removeAll { !selected.contains($0.repository) }
        next.unread.formIntersection(next.activity.map(\.id))
        lists = lists.filter { selected.contains($0.key) }
        errors = errors.filter { selected.contains($0.key) }
        inbox = next
        if !additions.isEmpty {
            Task {
                await checkNotifications(request: true)
                await refresh()
            }
        }
    }

    func refresh() async {
        guard !busy, !inbox.watches.isEmpty else { return }
        busy = true
        defer { busy = false }
        await checkNotifications()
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
                    content.userInfo = ["url": event.url.absoluteString]
                    await deliver(content, id: event.id)
                }
            } catch { errors[watch.id] = "Events: " + error.localizedDescription }
            do {
                let results = try await github.pullRequests(repository: watch.id, previous: lists[watch.id] ?? PullList())
                // Apply to the current list so archiving during a check is preserved.
                lists[watch.id, default: PullList()].update(results, checkedAt: start)
            } catch {
                errors[watch.id] = [errors[watch.id], "Pull requests: " + error.localizedDescription]
                    .compactMap { $0 }.joined(separator: "\n")
            }
        }
    }

    func checkNotifications(request: Bool = false) async {
        var settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            guard request else { return }
            do {
                _ = try await center.requestAuthorization(options: [.alert, .sound])
                settings = await center.notificationSettings()
            } catch {
                notificationError = error.localizedDescription
                return
            }
        }
        if settings.authorizationStatus == .denied {
            notificationWarning = "Notifications are off"
        } else if settings.alertSetting == .disabled || settings.alertStyle == .none {
            notificationWarning = "Banners are off"
        } else if settings.soundSetting == .disabled {
            notificationWarning = "Notification sounds are off"
        } else {
            notificationWarning = nil
        }
    }

    func testNotification() async {
        await checkNotifications(request: true)
        let content = UNMutableNotificationContent()
        content.title = "PR Radar"
        content.body = "Test notification for new pull request activity."
        await deliver(content, id: "test")
    }

    private func deliver(_ content: UNMutableNotificationContent, id: String) async {
        guard await center.notificationSettings().authorizationStatus != .denied else { return }
        content.sound = UNNotificationSound(named: UNNotificationSoundName("Radar.wav"))
        do {
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
            notificationError = nil
        } catch {
            notificationError = error.localizedDescription
        }
    }

    func archive(_ pull: PullRequest, repository: String, archived: Bool) {
        lists[repository]?.setArchived(pull.id, archived)
    }

    var cards: [ActivityCard] {
        ActivityCard.build(events: inbox.activity, lists: lists)
    }

    /// Unread events the Events tab can show. Events on archived PRs keep their state for a restore.
    var unread: Set<String> {
        cards.filter(\.showsInEvents).flatMap(\.rows)
            .reduce(into: Set()) { $0.formUnion($1.ids) }
            .intersection(inbox.unread)
    }

    func open(_ row: EventRow) {
        inbox.unread.subtract(row.ids)
        open(row.latest.id, url: row.latest.url)
    }

    func markAllRead() { inbox.unread.subtract(unread) }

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
