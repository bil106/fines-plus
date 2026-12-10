import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Asks for a store rating at a good moment: after the user has saved a few
/// expenses over several days, and never more often than [cooldown].
/// The OS decides whether the system dialog is actually shown.
class ReviewPromptService {
  static const _countKey = 'review_prompt_expense_count';
  static const _firstAtKey = 'review_prompt_first_expense_at';
  static const _lastAskedKey = 'review_prompt_last_asked_at';

  static const minExpenses = 3;
  static const minDaysSinceFirst = 3;
  static const cooldown = Duration(days: 90);

  /// Call after an expense was saved successfully. Never throws.
  static Future<void> onExpenseSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();

      final count = (prefs.getInt(_countKey) ?? 0) + 1;
      await prefs.setInt(_countKey, count);

      final firstAt = DateTime.tryParse(prefs.getString(_firstAtKey) ?? '') ?? now;
      if (prefs.getString(_firstAtKey) == null) {
        await prefs.setString(_firstAtKey, now.toIso8601String());
      }

      if (count < minExpenses) return;
      if (now.difference(firstAt).inDays < minDaysSinceFirst) return;

      final lastAsked = DateTime.tryParse(prefs.getString(_lastAskedKey) ?? '');
      if (lastAsked != null && now.difference(lastAsked) < cooldown) return;

      final review = InAppReview.instance;
      if (!await review.isAvailable()) return;

      await prefs.setString(_lastAskedKey, now.toIso8601String());
      await review.requestReview();
    } catch (e) {
      debugPrint('ReviewPromptService failed: $e');
    }
  }
}
