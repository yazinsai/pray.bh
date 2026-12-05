package bh.pray.app;

public class PrayerTimesLargeWidgetProvider extends PrayerTimesWidgetProvider {
    @Override
    protected int widgetLayout() {
        return R.layout.prayer_times_widget_large;
    }

    @Override
    protected boolean showsPrayerIcons() {
        return true;
    }
}
