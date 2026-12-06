import 'package:flutter/material.dart';

class AppStrings {
  AppStrings._();

  static const Map<String, Map<String, String>> _values = {
    'en': {
      'shop': 'Shop',
      'explore': 'Explore',
      'cart': 'Cart',
      'favourites': 'Favourites',
      'account': 'Account',
      'search_store': 'Search Store',
      'exclusive_offer': 'Exclusive Offer',
      'best_selling': 'Best Selling',
      'groceries': 'Groceries',
      'see_all': 'See all',
      'my_cart': 'My Cart',
      'go_to_checkout': 'Go to Checkout',
      'checkout': 'Checkout',
      'delivery_address': 'Delivery Address',
      'delivery_method': 'Delivery Method',
      'cod_section': 'Cash on Delivery (الدفع عند الاستلام)',
      'cod_title': 'Cash on Delivery (الدفع عند الاستلام)',
      'cod_subtitle':
          'Pay in cash to the delivery courier upon receiving your order (Free)',
      'paymob_section': 'Online Payment via Paymob Egypt',
      'paymob_card': 'Bank Card (Visa / Mastercard / Meeza)',
      'paymob_wallet': 'Mobile Wallet (Vodafone / Orange / Etisalat)',
      'place_order_cod': 'Place Order (Cash on Delivery)',
      'pay_with_paymob': 'Pay with Paymob',
      'my_orders': 'My Orders',
      'track_order': 'Track Order',
      'reorder': 'Reorder',
      'cancel': 'Cancel',
      'payment_methods': 'Payment Methods (Paymob & COD)',
      'store_policies': 'Store Info & Policies',
      'customer_support': 'Customer Support (WhatsApp / Call)',
      'language': 'Language (العربية)',
      'admin_panel': 'Merchant Admin Dashboard',
      'logout': 'Log Out',
      'signin_create': 'Sign In / Create Account',
      'add_to_basket': 'Add To Basket',
      'out_of_stock': 'Out of Stock',
      'write_review': 'Write a Review',
      'pin_gps': 'Pin Current GPS Location',
    },
    'ar': {
      'shop': 'المتجر',
      'explore': 'تصفح',
      'cart': 'السلة',
      'favourites': 'المفضلة',
      'account': 'حسابي',
      'search_store': 'ابحث في المتجر',
      'exclusive_offer': 'عروض حصرية',
      'best_selling': 'الأكثر مبيعاً',
      'groceries': 'البقالة',
      'see_all': 'عرض الكل',
      'my_cart': 'سلة المشتريات',
      'go_to_checkout': 'إتمام الطلب',
      'checkout': 'الدفع وإتمام الطلب',
      'delivery_address': 'عنوان التوصيل',
      'delivery_method': 'طريقة التوصيل',
      'cod_section': 'الدفع عند الاستلام',
      'cod_title': 'الدفع عند الاستلام (كاش)',
      'cod_subtitle': 'ادفع نقداً لمندوب التوصيل عند استلام طلبك (بدون رسوم إضافية)',
      'paymob_section': 'الدفع الإلكتروني عبر Paymob مصر',
      'paymob_card': 'بطاقة بنكية (فيزا / ماستركارد / ميزة)',
      'paymob_wallet': 'محفظة إلكترونية (فودافون / أورانج / اتصالات / WE)',
      'place_order_cod': 'تأكيد الطلب (الدفع عند الاستلام)',
      'pay_with_paymob': 'ادفع الآن عبر Paymob',
      'my_orders': 'طلباتي',
      'track_order': 'تتبع الطلب',
      'reorder': 'إعادة الطلب',
      'cancel': 'إلغاء',
      'payment_methods': 'طرق الدفع (Paymob والدفع عند الاستلام)',
      'store_policies': 'معلومات المتجر والسياسات',
      'customer_support': 'خدمة العملاء (واتساب / اتصال)',
      'language': 'اللغة (English)',
      'admin_panel': 'لوحة تحكم التاجر (الإدارة)',
      'logout': 'تسجيل الخروج',
      'signin_create': 'تسجيل الدخول / إنشاء حساب',
      'add_to_basket': 'أضف إلى السلة',
      'out_of_stock': 'نفذت الكمية',
      'write_review': 'أضف تقييمك',
      'pin_gps': 'تحديد موقعي الحالي بالـ GPS',
    },
  };

  static String of(BuildContext context, String key) {
    final code = Localizations.maybeLocaleOf(context)?.languageCode ?? 'en';
    final langMap = _values[code] ?? _values['en']!;
    return langMap[key] ?? _values['en']![key] ?? key;
  }
}

extension LocalizationExt on BuildContext {
  String tr(String key) => AppStrings.of(this, key);
  bool get isArabic =>
      (Localizations.maybeLocaleOf(this)?.languageCode ?? 'en') == 'ar';
}
