import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Funnel events from first launch to purchase. No personal data in any of
/// them: no email, plate or user id. Logging never throws or blocks the UI.
///
/// Milestones (onboarding, car, first expense, first reminder) are sent once
/// per install, so an account that already had data sends them on its first
/// such action after updating; filter by first_open to read the funnel.
class AnalyticsEvents {
  static const _sentPrefix = 'analytics_sent_';

  @visibleForTesting
  static Future<void> Function(String name, Map<String, Object>? parameters) send = _sendToFirebase;

  static void onboardingCompleted() => unawaited(_logOnce('onboarding_completed'));

  /// [method]: email, google, facebook or apple.
  static void registrationCompleted(String method) =>
      unawaited(_log('registration_completed', {'method': method}));

  static void vehicleAdded() => unawaited(_logOnce('vehicle_added'));

  static void firstExpenseAdded() => unawaited(_logOnce('first_expense_added'));

  static void firstReminderCreated() => unawaited(_logOnce('first_reminder_created'));

  static void paywallViewed() => unawaited(_log('paywall_viewed'));

  static void purchaseStarted(String productId) =>
      unawaited(_log('purchase_started', {'product_id': productId}));

  /// [reason] is a short code, never a raw exception message.
  static void purchaseFailed(String reason) => unawaited(_log('purchase_failed', {'reason': reason}));

  static void purchaseSucceeded(String productId) =>
      unawaited(_log('purchase_success', {'product_id': productId}));

  static Future<void> _log(String name, [Map<String, Object>? parameters]) async {
    try {
      await send(name, parameters);
    } catch (e) {
      debugPrint('AnalyticsEvents: $name not sent: $e');
    }
  }

  static Future<void> _logOnce(String name) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = '$_sentPrefix$name';
      if (prefs.getBool(key) ?? false) return;
      // Marked before sending so two quick saves can't both send it.
      await prefs.setBool(key, true);
      await send(name, null);
    } catch (e) {
      debugPrint('AnalyticsEvents: $name not sent: $e');
    }
  }

  static Future<void> _sendToFirebase(String name, Map<String, Object>? parameters) =>
      FirebaseAnalytics.instance.logEvent(name: name, parameters: parameters);
}
