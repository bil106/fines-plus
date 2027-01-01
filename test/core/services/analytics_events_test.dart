import 'package:fines_plus/core/services/analytics_events.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final sent = <(String, Map<String, Object>?)>[];

  setUp(() {
    sent.clear();
    SharedPreferences.setMockInitialValues({});
    AnalyticsEvents.send = (name, parameters) async => sent.add((name, parameters));
  });

  test('a milestone is sent once per install, even on quick repeats', () async {
    AnalyticsEvents.vehicleAdded();
    AnalyticsEvents.vehicleAdded();
    await pumpEventQueue();
    AnalyticsEvents.vehicleAdded();
    await pumpEventQueue();

    expect(sent.map((e) => e.$1), ['vehicle_added']);
  });

  test('purchase events are sent every time, with their parameter', () async {
    AnalyticsEvents.purchaseStarted('yearly_2549');
    AnalyticsEvents.purchaseFailed('canceled');
    AnalyticsEvents.purchaseFailed('canceled');
    await pumpEventQueue();

    expect(sent.map((e) => e.$1), ['purchase_started', 'purchase_failed', 'purchase_failed']);
    expect(sent.first.$2, {'product_id': 'yearly_2549'});
    expect(sent.last.$2, {'reason': 'canceled'});
  });

  test('a failing analytics backend never reaches the caller', () async {
    AnalyticsEvents.send = (_, _) async => throw StateError('no Firebase');

    AnalyticsEvents.paywallViewed();
    AnalyticsEvents.onboardingCompleted();
    await pumpEventQueue();
  });
}
