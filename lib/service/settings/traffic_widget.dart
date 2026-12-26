import 'package:home_widget/home_widget.dart';

enum HomeWidgetSize {
  big('net.yuandev.onexray.widget.TrafficWidgetProvider'),
  small('net.yuandev.onexray.widget.SmallWidgetProvider');

  const HomeWidgetSize(this.provider);

  final String provider;
}

class TrafficWidgetService {
  Future<bool> requestPin(HomeWidgetSize size) async {
    if (await HomeWidget.isRequestPinWidgetSupported() != true) return false;
    await HomeWidget.requestPinWidget(qualifiedAndroidName: size.provider);
    // The launcher owns confirmation. Completing this request is not proof that
    // the user added a widget; normal provider callbacks draw the initial state.
    return true;
  }
}
