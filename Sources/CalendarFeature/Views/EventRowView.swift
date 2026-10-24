import SwiftUI
import EventKit
import DesignSystem

public struct EventRowView: View {
    let event: EKEvent

    private var meetingURL: URL? {
        if let url = event.url, isMeetingURL(url) {
            return url
        }
        if let notes = event.notes {
            return extractMeetingURL(from: notes)
        }
        return nil
    }

    public init(event: EKEvent) {
        self.event = event
    }

    public var body: some View {
        HStack(spacing: Spacing.xs) {
            // Calendar Color Dot
            Circle()
                .fill(calendarColor)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 1) {
                Text(event.title ?? "Untitled Event")
                    .font(.notchBody)
                    .foregroundStyle(.white)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Text(timeRangeString)
                        .font(.notchCaption)
                        .foregroundStyle(Color.notchSecondary)

                    if let loc = event.location, !loc.isEmpty {
                        Text("• \(loc)")
                            .font(.notchCaption)
                            .foregroundStyle(Color.notchSecondary)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 0)

            if let url = meetingURL {
                Button(action: { NSWorkspace.shared.open(url) }) {
                    Text("Join")
                        .font(.notchCaption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.notchAccent, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.notchSurface, in: RoundedRectangle(cornerRadius: CornerRadius.button))
    }

    private var calendarColor: Color {
        if let cgColor = event.calendar?.cgColor {
            return Color(cgColor: cgColor)
        }
        return Color.notchAccent
    }

    private var timeRangeString: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return "\(formatter.string(from: event.startDate)) - \(formatter.string(from: event.endDate))"
    }

    private func isMeetingURL(_ url: URL) -> Bool {
        let s = url.absoluteString.lowercased()
        return s.contains("zoom.us") || s.contains("meet.google.com") || s.contains("teams.microsoft.com") || s.contains("webex.com")
    }

    private func extractMeetingURL(from text: String) -> URL? {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let matches = detector?.matches(in: text, options: [], range: NSRange(location: 0, length: text.utf16.count)) ?? []
        for match in matches {
            if let url = match.url, isMeetingURL(url) {
                return url
            }
        }
        return nil
    }
}
