import 'package:home_widget/home_widget.dart';

class WidgetService {
  static Future<void> updateWidget({
    String? location,
    String? temp,
    String? nextPrayer,
  }) async {
    try {
      if (location != null) {
        await HomeWidget.saveWidgetData('widget_location', location);
      }
      if (temp != null) {
        await HomeWidget.saveWidgetData('widget_temp', temp);
      }
      if (nextPrayer != null) {
        await HomeWidget.saveWidgetData('widget_next_prayer', nextPrayer);
      }
      await HomeWidget.updateWidget(androidName: 'AbhawaWidgetProvider');
    } catch (_) {}
  }
}
