import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

class IconHelper {
  static const Map<String, IconData> icons = {
    'account_balance_wallet': Symbols.account_balance_wallet_rounded,
    'account_balance': Symbols.account_balance_rounded,
    'credit_card': Symbols.credit_card_rounded,
    'savings': Symbols.savings_rounded,
    'trending_up': Symbols.trending_up_rounded,
    'restaurant': Symbols.restaurant_rounded,
    'directions_car': Symbols.directions_car_rounded,
    'shopping_bag': Symbols.shopping_bag_rounded,
    'movie': Symbols.movie_rounded,
    'receipt_long': Symbols.receipt_long_rounded,
    'medical_services': Symbols.medical_services_rounded,
    'payments': Symbols.payments_rounded,
    'business': Symbols.business_rounded,
    'card_giftcard': Symbols.card_giftcard_rounded,
    'more_horiz': Symbols.more_horiz_rounded,
    'swap_horiz': Symbols.swap_horiz_rounded,
    'local_cafe': Symbols.local_cafe_rounded,
    'fastfood': Symbols.fastfood_rounded,
    'shopping_cart': Symbols.shopping_cart_rounded,
    'local_gas_station': Symbols.local_gas_station_rounded,
    'flight': Symbols.flight_rounded,
    'home': Symbols.home_rounded,
    'bolt': Symbols.bolt_rounded,
    'water_drop': Symbols.water_drop_rounded,
    'wifi': Symbols.wifi_rounded,
    'phone_android': Symbols.phone_android_rounded,
    'smartphone': Symbols.smartphone_rounded,
    'sports_esports': Symbols.sports_esports_rounded,
    'sports_soccer': Symbols.sports_soccer_rounded,
    'fitness_center': Symbols.fitness_center_rounded,
    'medication': Symbols.medication_rounded,
    'school': Symbols.school_rounded,
    'work': Symbols.work_rounded,
    'pets': Symbols.pets_rounded,
    'child_care': Symbols.child_care_rounded,
    'family_restroom': Symbols.family_restroom_rounded,
    'checkroom': Symbols.checkroom_rounded,
    'dry_cleaning': Symbols.dry_cleaning_rounded,
    'build': Symbols.build_rounded,
    'computer': Symbols.computer_rounded,
    'laptop_mac': Symbols.laptop_mac_rounded,
    'headphones': Symbols.headphones_rounded,
    'book': Symbols.book_rounded,
    'menu_book': Symbols.menu_book_rounded,
    'brush': Symbols.brush_rounded,
    'spa': Symbols.spa_rounded,
    'subscriptions': Symbols.subscriptions_rounded,
    'apartment': Symbols.apartment_rounded,
    'emoji_events': Symbols.emoji_events_rounded,
    'volunteer_activism': Symbols.volunteer_activism_rounded,
    'category': Symbols.category_rounded,
  };

  static String getIconName(IconData icon) {
    return icons.entries
        .firstWhere(
          (entry) => entry.value.codePoint == icon.codePoint,
          orElse: () =>
              const MapEntry('category', Symbols.category_rounded),
        )
        .key;
  }

  static IconData getIcon(String name) {
    return icons[name] ?? Symbols.category_rounded;
  }
}
