import EventKit
import Foundation
import Diagnostics

@MainActor
@Observable
public final class CalendarStore {
    public enum AuthState: Equatable {
        case unknown
        case authorized
        case denied
        case restricted
    }

    public var authState: AuthState = .unknown
    public var todayEvents: [EKEvent] = []
    public var allDayEvents: [EKEvent] = []
    public var isLoading: Bool = false
    public var error: String? = nil

    private let store = EKEventStore()
    private var changeObserver: NSObjectProtocol? = nil
    private let log = AppLogger(category: "CalendarFeature")

    public var nextEvent: EKEvent? {
        todayEvents.first { !$0.isAllDay && $0.startDate > Date() }
    }

    public init() {}

    public func requestAccess() async {
        do {
            let granted = try await store.requestFullAccessToEvents()
            authState = granted ? .authorized : .denied
            if granted {
                await loadTodayEvents()
            }
        } catch {
            authState = .denied
            self.error = error.localizedDescription
            log.error("Calendar access request failed: \(error.localizedDescription)")
        }
    }

    public func loadTodayEvents() async {
        guard authState == .authorized else { return }
        isLoading = true
        defer { isLoading = false }

        let calendar = Calendar.current
        let now = Date()
        let startOfDay = calendar.startOfDay(for: now)
        let endOfDay = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: now) ?? now

        let predicate = store.predicateForEvents(withStart: startOfDay, end: endOfDay, calendars: nil)
        let events = store.events(matching: predicate).sorted { $0.startDate < $1.startDate }

        self.allDayEvents = events.filter { $0.isAllDay }
        self.todayEvents = events.filter { !$0.isAllDay }
        log.info("Loaded \(events.count) calendar events for today")
    }

    public func refresh() async {
        if authState == .unknown {
            await requestAccess()
        } else if authState == .authorized {
            await loadTodayEvents()
        }
    }

    public func startObservingChanges() {
        guard changeObserver == nil else { return }
        changeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: store,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                await self?.loadTodayEvents()
            }
        }
    }

    public func stopObservingChanges() {
        if let obs = changeObserver {
            NotificationCenter.default.removeObserver(obs)
            changeObserver = nil
        }
    }
}
