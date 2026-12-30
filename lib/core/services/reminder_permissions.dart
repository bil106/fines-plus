import 'dart:io';

import 'package:core_localization/generated/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Notification (and Android exact-alarm) permissions, requested only when
/// the user is saving something that has to remind them, after an
/// explanation - never at app start.
class ReminderPermissions {
  /// Set once the user agreed and saw the system prompts, so a refusal there
  /// isn't followed by the same explanation on every save.
  static const _requestedKey = 'reminder_permissions_requested';

  static Future<void> ensure(BuildContext context) async {
    final plugin = FlutterLocalNotificationsPlugin();
    final android = Platform.isAndroid
        ? plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        : null;
    final ios = Platform.isIOS
        ? plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        : null;
    if (android == null && ios == null) return;

    try {
      final notificationsGranted = android != null
          ? await android.areNotificationsEnabled() ?? false
          : (await ios!.checkPermissions())?.isEnabled ?? false;
      final exactGranted = android == null || (await android.canScheduleExactNotifications() ?? false);
      if (notificationsGranted && exactGranted) return;
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_requestedKey) ?? false) return;
      if (!context.mounted || !await _explain(context)) return;
      await prefs.setBool(_requestedKey, true);

      if (android != null) {
        if (!notificationsGranted) await android.requestNotificationsPermission();
        if (!exactGranted) await android.requestExactAlarmsPermission();
      } else {
        await ios!.requestPermissions(alert: true, badge: true, sound: true);
      }
    } catch (e, st) {
      // Saving the user's data matters more than the permission prompt.
      debugPrint('ReminderPermissions failed: $e\n$st');
    }
  }

  static Future<bool> _explain(BuildContext context) async {
    final allowed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(S.of(context).reminder_permission_title),
        content: Text(S.of(context).reminder_permission_body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(S.of(context).reminder_permission_later),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(S.of(context).reminder_permission_allow),
          ),
        ],
      ),
    );
    return allowed ?? false;
  }
}
