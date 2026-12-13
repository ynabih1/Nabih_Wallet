import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

class HomeWidgetHelper {
  static Future<void> updateBalance({
    required double balance,
    required String currencySymbol,
  }) async {
    try {
      final safe = balance.abs() < 0.005 ? 0.0 : balance;
      final formatted = NumberFormat('#,##0', 'en_US').format(safe.abs());
      final sign = safe < 0 ? '-' : '';
      final balanceText = '\u2066$sign$formatted $currencySymbol\u2069';

      await HomeWidget.saveWidgetData<String>('balance', balanceText);
      await HomeWidget.updateWidget(
        androidName: 'WalletWidgetProvider',
        iOSName: 'WalletWidget',
      );
    } catch (e) {
      debugPrint('Error updating widget: $e');
    }
  }
}
