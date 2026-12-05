package bh.pray.app;

public final class QiblaDirection {
    private static final double BAHRAIN_LATITUDE = 26.0667;
    private static final double BAHRAIN_LONGITUDE = 50.5577;
    private static final double KAABA_LATITUDE = 21.422487;
    private static final double KAABA_LONGITUDE = 39.826206;

    public static final int BAHRAIN_BEARING_DEGREES = roundedBearing(
        BAHRAIN_LATITUDE,
        BAHRAIN_LONGITUDE,
        KAABA_LATITUDE,
        KAABA_LONGITUDE
    );
    public static final String BAHRAIN_CARDINAL = "WSW";
    public static final String BAHRAIN_DESCRIPTION = "West-southwest";

    private QiblaDirection() {}

    static int roundedBearing(
        double latitude,
        double longitude,
        double destinationLatitude,
        double destinationLongitude
    ) {
        double lat1 = Math.toRadians(latitude);
        double lat2 = Math.toRadians(destinationLatitude);
        double deltaLongitude = Math.toRadians(destinationLongitude - longitude);

        double y = Math.sin(deltaLongitude) * Math.cos(lat2);
        double x = Math.cos(lat1) * Math.sin(lat2)
            - Math.sin(lat1) * Math.cos(lat2) * Math.cos(deltaLongitude);
        double bearing = Math.toDegrees(Math.atan2(y, x));
        double normalized = (bearing + 360.0) % 360.0;
        return (int) Math.round(normalized);
    }
}
