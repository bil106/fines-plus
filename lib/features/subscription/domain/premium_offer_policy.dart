import 'package:shared_preferences/shared_preferences.dart';

/// Premium is offered once, and only to someone who has already got value out
/// of the app: on the launch after their first expense or reminder.
class PremiumOfferPolicy {
  static const _valueReachedKey = 'premium_value_reached';
  static const _offeredKey = 'premium_offered';

  final SharedPreferences _prefs;

  const PremiumOfferPolicy(this._prefs);

  bool get isDue => (_prefs.getBool(_valueReachedKey) ?? false) && !(_prefs.getBool(_offeredKey) ?? false);

  Future<void> markValueReached() => _prefs.setBool(_valueReachedKey, true);

  Future<void> markOffered() => _prefs.setBool(_offeredKey, true);
}
