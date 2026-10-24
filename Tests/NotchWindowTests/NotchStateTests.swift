import XCTest
@testable import NotchWindow

@MainActor
final class NotchStateTests: XCTestCase {
    func testInitialState() {
        let sm = NotchStateMachine()
        XCTAssertEqual(sm.state, .collapsed)
    }

    func testHoverTransitions() {
        let sm = NotchStateMachine()
        sm.hoverEntered()
        XCTAssertEqual(sm.state, .hovered)

        sm.transition(to: .collapsed)
        XCTAssertEqual(sm.state, .collapsed)
    }

    func testExpandAndCollapseCycle() {
        let sm = NotchStateMachine()
        sm.userRequestedExpand()
        XCTAssertEqual(sm.state, .expanding)

        sm.expandDidComplete()
        XCTAssertEqual(sm.state, .expanded)

        sm.userRequestedCollapse()
        XCTAssertEqual(sm.state, .collapsing)

        sm.collapseDidComplete()
        XCTAssertEqual(sm.state, .collapsed)
    }

    func testInvalidTransitionPrevention() {
        let sm = NotchStateMachine()
        // Cannot jump directly from collapsed to expanded without expanding
        let result = sm.transition(to: .expanded)
        XCTAssertFalse(result)
        XCTAssertEqual(sm.state, .collapsed)
    }

    func testGeometryComputation() {
        let fakeScreenFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let geo = NotchGeometry(
            screenFrame: fakeScreenFrame,
            scaleFactor: 2.0,
            hasPhysicalNotch: false,
            notchOrigin: CGPoint(x: 620, y: 862),
            notchWidth: 200,
            notchHeight: 38,
            canvasSize: CGSize(width: 440, height: 130)
        )

        XCTAssertFalse(geo.hasPhysicalNotch)
        XCTAssertEqual(geo.canvasSize.width, 440)
        XCTAssertEqual(geo.panelFrame.width, 440)
        XCTAssertEqual(geo.panelFrame.height, 130)
    }
}
