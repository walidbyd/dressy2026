import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/widgets.dart';

class DressyAnalyticsService {
  DressyAnalyticsService._();

  static final DressyAnalyticsService instance = DressyAnalyticsService._();

  FirebaseAnalytics get _analytics => FirebaseAnalytics.instance;

  NavigatorObserver get observer =>
      FirebaseAnalyticsObserver(analytics: _analytics);

  Future<void> setUserId(String? userId) async {
    try {
      final String clean = (userId ?? '').trim();
      await _analytics.setUserId(
        id: (clean.isEmpty || clean == 'nologinuser') ? null : clean,
      );
    } catch (_) {}
  }

  Future<void> logLogin(String method) async {
    try {
      await _analytics.logLogin(loginMethod: method);
    } catch (_) {}
  }

  Future<void> logSignUp(String method) async {
    try {
      await _analytics.logSignUp(signUpMethod: method);
    } catch (_) {}
  }

  Future<void> logViewItem({
    required String itemId,
    required String itemName,
    String? category,
    double? price,
  }) async {
    try {
      if (itemId.trim().isEmpty) {
        return;
      }
      await _analytics.logViewItem(
        currency: 'DZD',
        value: price,
        items: <AnalyticsEventItem>[
          AnalyticsEventItem(
            itemId: itemId.trim(),
            itemName: itemName.trim().isNotEmpty ? itemName.trim() : itemId,
            itemCategory:
                (category != null && category.trim().isNotEmpty) ? category.trim() : null,
            price: price,
            currency: 'DZD',
          ),
        ],
      );
    } catch (_) {}
  }

  Future<void> logFilterItems({
    required String filterType,
    required String filterValue,
  }) async {
    try {
      await _analytics.logEvent(
        name: 'filter_items',
        parameters: <String, Object>{
          'filter_type': filterType,
          'filter_value': filterValue.trim().isEmpty ? 'all' : filterValue.trim(),
        },
      );
    } catch (_) {}
  }

  Future<void> logBeginCheckout({
    required String itemId,
    required String itemName,
    required double value,
  }) async {
    try {
      await _analytics.logBeginCheckout(
        currency: 'DZD',
        value: value,
        items: <AnalyticsEventItem>[
          AnalyticsEventItem(
            itemId: itemId.trim(),
            itemName: itemName.trim().isNotEmpty ? itemName.trim() : itemId,
            price: value,
            currency: 'DZD',
            quantity: 1,
          ),
        ],
      );
    } catch (_) {}
  }

  Future<void> logPurchase({
    required String transactionId,
    required double value,
    String currency = 'DZD',
  }) async {
    try {
      await _analytics.logPurchase(
        currency: currency,
        transactionId: transactionId,
        value: value,
      );
    } catch (_) {}
  }

  Future<void> logPublishListing({
    required String action,
    String? itemId,
    String? category,
  }) async {
    try {
      final Map<String, Object> params = <String, Object>{
        'action': action,
      };
      if (itemId != null && itemId.trim().isNotEmpty) {
        params['item_id'] = itemId.trim();
      }
      if (category != null && category.trim().isNotEmpty) {
        params['category'] = category.trim();
      }
      await _analytics.logEvent(name: 'publish_listing', parameters: params);
    } catch (_) {}
  }

  Future<void> logShareStory({
    required String platform,
    required bool hasTaggedProduct,
  }) async {
    try {
      await _analytics.logEvent(
        name: 'share_story',
        parameters: <String, Object>{
          'platform': platform,
          'has_tagged_product': hasTaggedProduct ? 1 : 0,
        },
      );
    } catch (_) {}
  }
}
