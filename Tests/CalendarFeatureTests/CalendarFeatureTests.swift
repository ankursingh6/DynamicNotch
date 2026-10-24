import XCTest
import EventKit
@testable import CalendarFeature

@MainActor
final class CalendarFeatureTests: XCTestCase {
    func testInitialCalendarStoreState() {
        let store = CalendarStore()
        XCTAssertEqual(store.authState, .unknown)
        XCTAssertEqual(store.todayEvents.count, 0)
    }
}
