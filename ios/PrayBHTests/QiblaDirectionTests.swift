import XCTest
@testable import PrayBH

final class QiblaDirectionTests: XCTestCase {
    func testBahrainQiblaIsFixedWestSouthwestWithoutLocation() {
        XCTAssertEqual(QiblaDirection.bahrainBearingDegrees, 247)
        XCTAssertEqual(QiblaDirection.bahrainCardinal, "WSW")
        XCTAssertEqual(QiblaDirection.bahrainDescription, "West-southwest")
    }

    func testBearingFormulaNormalizesNorthboundRoutes() {
        XCTAssertEqual(
            QiblaDirection.roundedBearing(
                latitude: 0,
                longitude: 0,
                destinationLatitude: 1,
                destinationLongitude: 0
            ),
            0
        )
    }
}
