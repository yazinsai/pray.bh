import Foundation

struct QiblaDirection {
    static let bahrainBearingDegrees = roundedBearing(
        latitude: 26.0667,
        longitude: 50.5577,
        destinationLatitude: 21.422487,
        destinationLongitude: 39.826206
    )
    static let bahrainCardinal = "WSW"
    static let bahrainDescription = "West-southwest"

    static func roundedBearing(
        latitude: Double,
        longitude: Double,
        destinationLatitude: Double,
        destinationLongitude: Double
    ) -> Int {
        let lat1 = latitude * .pi / 180
        let lat2 = destinationLatitude * .pi / 180
        let deltaLongitude = (destinationLongitude - longitude) * .pi / 180

        let y = sin(deltaLongitude) * cos(lat2)
        let x = cos(lat1) * sin(lat2)
            - sin(lat1) * cos(lat2) * cos(deltaLongitude)
        let bearing = atan2(y, x) * 180 / .pi
        let normalized = bearing.truncatingRemainder(dividingBy: 360) + 360
        return Int(normalized.truncatingRemainder(dividingBy: 360).rounded())
    }
}
