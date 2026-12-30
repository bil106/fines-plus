import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Google's ad consent form (UMP), required in the EEA and the UK. The message
/// itself is created and published per app in AdMob → Privacy & messaging.
class AdConsent {
  static Future<bool>? _request;

  /// Shows the form when one is still due, then says whether ads may be
  /// requested. Called before the first banner, so subscribers never see it.
  static Future<bool> canRequestAds() => _request ??= _gather();

  static Future<bool> _gather() async {
    // The update fails when offline or while the app has no published message;
    // the ad SDK then limits what it serves by itself.
    if (!await _updateInfo()) {
      _request = null;
      return true;
    }
    final closed = Completer<void>();
    await ConsentForm.loadAndShowConsentFormIfRequired((_) => closed.complete());
    await closed.future;
    final allowed = await ConsentInformation.instance.canRequestAds();
    if (!allowed) _request = null;
    return allowed;
  }

  /// Whether this user must be offered a way to change their choice.
  static Future<bool> privacyOptionsRequired() async {
    await _updateInfo();
    final status = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
    return status == PrivacyOptionsRequirementStatus.required;
  }

  static Future<void> showPrivacyOptions() => ConsentForm.showPrivacyOptionsForm((_) {});

  static Future<bool> _updateInfo() {
    final updated = Completer<bool>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => updated.complete(true),
      (_) => updated.complete(false),
    );
    return updated.future;
  }
}
