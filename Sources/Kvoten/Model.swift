import AppKit
import KvotenCore
import Observation
import ServiceManagement

@MainActor @Observable
final class Model {
    struct Status {
        var reading: Reading?
        var updated: Date?
        var error: ReadError?
        var isLoading = false
    }

    private(set) var statuses: [Provider: Status] = [:]
    private(set) var disabled: Set<Provider>
    private(set) var installed: Set<Provider> = []
    private(set) var opensAtLogin = false
    private(set) var loginItemNeedsApproval = false
    let demo: Bool

    @ObservationIgnored private var alerts: Alerts
    @ObservationIgnored private let notifier = Notifier()
    private static let refreshInterval: TimeInterval = 300

    init(demo: Bool) {
        self.demo = demo
        let defaults = UserDefaults.standard
        disabled = Set((defaults.stringArray(forKey: "disabled") ?? []).compactMap(Provider.init))
        alerts = defaults.data(forKey: "alerts").flatMap { try? JSONDecoder().decode(Alerts.self, from: $0) } ?? Alerts()
    }

    var visible: [Provider] { Provider.allCases.filter { installed.contains($0) && !disabled.contains($0) } }
    var isLoading: Bool { visible.contains { statuses[$0]?.isLoading == true } }

    /// The limit closest to running out for each tool, or nil without a current reading.
    var menuBarLevels: [Double?] {
        visible.filter(\.hasLimits).map { provider in
            guard let status = statuses[provider], status.error == nil else { return nil }
            return status.reading?.limits.map(\.usedPercent).max()
        }
    }

    func run() async {
        updateInstalled()
        updateLoginItem()
        if demo {
            for provider in Provider.allCases { statuses[provider] = Status(reading: .sample(provider), updated: Date()) }
            return
        }
        notifier.start()
        let wake = Task {
            for await _ in NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.didWakeNotification).map({ _ in () }) {
                refresh()
            }
        }
        defer { wake.cancel() }
        while !Task.isCancelled {
            refresh()
            try? await Task.sleep(for: .seconds(Self.refreshInterval))
        }
    }

    func refresh() {
        updateInstalled()
        for provider in visible { fetch(provider) }
    }

    /// Called when the panel opens. Retries failures and picks up changes made elsewhere.
    func panelOpened() {
        updateInstalled()
        updateLoginItem()
        for provider in visible {
            let status = statuses[provider]
            let age = status?.updated.map { Date().timeIntervalSince($0) } ?? .infinity
            if status?.error != nil || age > 60 { fetch(provider) }
        }
    }

    func setEnabled(_ provider: Provider, _ enabled: Bool) {
        if enabled {
            disabled.remove(provider)
            fetch(provider)
        } else {
            disabled.insert(provider)
        }
        guard !demo else { return }
        UserDefaults.standard.set(disabled.map(\.rawValue).sorted(), forKey: "disabled")
    }

    func setOpensAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Couldn't change the login item: %@", error.localizedDescription)
        }
        updateLoginItem()
    }

    private func updateLoginItem() {
        opensAtLogin = SMAppService.mainApp.status == .enabled
        loginItemNeedsApproval = SMAppService.mainApp.status == .requiresApproval
    }

    private func updateInstalled() {
        installed = demo ? Set(Provider.allCases) : Set(Provider.allCases.filter(\.isInstalled))
    }

    private func fetch(_ provider: Provider) {
        guard !demo, statuses[provider]?.isLoading != true else { return }
        statuses[provider, default: Status()].isLoading = true
        Task {
            do throws(ReadError) {
                let reading = try await provider.read()
                statuses[provider] = Status(reading: reading, updated: Date())
                if !disabled.contains(provider) { notify(provider, reading.limits) }
            } catch {
                statuses[provider]?.error = error
                statuses[provider]?.isLoading = false
            }
        }
    }

    private func notify(_ provider: Provider, _ limits: [Limit]) {
        let reset = alerts.update(limits, provider: provider, now: Date())
        if !reset.isEmpty { notifier.sendReset(reset, provider: provider) }
        UserDefaults.standard.set(try? JSONEncoder().encode(alerts), forKey: "alerts")
    }
}

extension Reading {
    static func sample(_ provider: Provider) -> Reading {
        func limit(_ period: Limit.Period, _ used: Double, hours: Double, group: String? = nil) -> Limit {
            Limit(period: period, group: group, usedPercent: used, resetsAt: Date().addingTimeInterval(hours * 3600))
        }
        return switch provider {
        case .claude: .limits([limit(.session, 24, hours: 3.3), limit(.weekly, 46, hours: 64)])
        case .codex: .limits([limit(.session, 37, hours: 2.2), limit(.weekly, 86, hours: 31)])
        case .antigravity: .limits([limit(.session, 12, hours: 4.1, group: "Gemini Models"), limit(.weekly, 58, hours: 90, group: "Gemini Models")])
        case .opencode: .usage([Usage(days: 1, tokens: 1_240_000, cost: 0.42), Usage(days: 7, tokens: 9_800_000, cost: 3.1),
                                Usage(days: 30, tokens: 41_500_000, cost: 12.75)])
        }
    }
}
