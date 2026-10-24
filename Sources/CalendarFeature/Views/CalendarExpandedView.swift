import SwiftUI
import EventKit
import DesignSystem

public struct CalendarExpandedView: View {
    @Bindable var store: CalendarStore

    public init(store: CalendarStore) {
        self.store = store
    }

    public var body: some View {
        Group {
            switch store.authState {
            case .unknown:
                VStack(spacing: Spacing.xs) {
                    ProgressView()
                        .scaleEffect(0.8)
                    Text("Requesting Calendar Access...")
                        .font(.notchCaption)
                        .foregroundStyle(Color.notchSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .denied, .restricted:
                VStack(spacing: Spacing.sm) {
                    Image(systemName: "calendar.badge.exclamationmark")
                        .font(.system(size: 24))
                        .foregroundStyle(Color.notchDestructive)

                    Text("Calendar Access Denied")
                        .font(.notchBody)
                        .foregroundStyle(.white)

                    Button("Open System Settings") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.notchCaption)
                    .foregroundStyle(Color.notchAccent)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .authorized:
                if store.isLoading {
                    ProgressView()
                        .scaleEffect(0.8)
                } else if store.todayEvents.isEmpty && store.allDayEvents.isEmpty {
                    VStack(spacing: Spacing.xs) {
                        Image(systemName: "calendar")
                            .font(.system(size: 24))
                            .foregroundStyle(Color.notchSecondary)
                        Text("No events scheduled for today 🗓️")
                            .font(.notchCaption)
                            .foregroundStyle(Color.notchSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(store.allDayEvents, id: \.eventIdentifier) { event in
                                HStack {
                                    Text("ALL DAY")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(Color.notchAccent)
                                    Text(event.title ?? "Event")
                                        .font(.notchCaption)
                                        .foregroundStyle(.white)
                                    Spacer()
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.notchSurface, in: RoundedRectangle(cornerRadius: CornerRadius.button))
                            }

                            ForEach(store.todayEvents, id: \.eventIdentifier) { event in
                                EventRowView(event: event)
                            }
                        }
                    }
                }
            }
        }
    }
}
