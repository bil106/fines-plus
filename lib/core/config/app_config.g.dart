// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_config.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppConfig _$AppConfigFromJson(Map<String, dynamic> json) => AppConfig(
  brandName: json['brandName'] as String,
  primaryColorHex: json['primaryColorHex'] as String,
  logoAssetPath: json['logoAssetPath'] as String,
  supportEmail: json['supportEmail'] as String,
  phoneNumber: json['phoneNumber'] as String,
  viberNumber: json['viberNumber'] as String,
  market: json['market'] as String? ?? 'UA',
  finesCheckEnabled: json['finesCheckEnabled'] as bool? ?? true,
  facebookLoginEnabled: json['facebookLoginEnabled'] as bool? ?? true,
  moneyBackGuaranteeEnabled: json['moneyBackGuaranteeEnabled'] as bool? ?? true,
  paywallHeroAsset:
      json['paywallHeroAsset'] as String? ??
      'assets/images/paywall/hero_car_city.png',
  termsUrl: json['termsUrl'] as String?,
  privacyPolicyUrl: json['privacyPolicyUrl'] as String?,
  copyOverrides: (json['copyOverrides'] as Map<String, dynamic>?)?.map(
    (k, e) => MapEntry(k, e as String),
  ),
  bannerAdUnitIdAndroid: json['bannerAdUnitIdAndroid'] as String?,
  surfaceBgHex: json['surfaceBgHex'] as String? ?? '#F5F3ED',
  surfaceBorderHex: json['surfaceBorderHex'] as String? ?? '#E6E1D2',
  dividerHex: json['dividerHex'] as String? ?? '#E7E3D6',
  alertBgHex: json['alertBgHex'] as String? ?? '#FBE1E1',
  alertBorderHex: json['alertBorderHex'] as String? ?? '#F3B9B9',
  alertFgHex: json['alertFgHex'] as String? ?? '#B23A3E',
  statusSuccessHex: json['statusSuccessHex'] as String? ?? '#198B49',
  statusSuccessBgHex: json['statusSuccessBgHex'] as String? ?? '#DEF4E6',
  statusWarningHex: json['statusWarningHex'] as String? ?? '#BA8700',
  statusDangerHex: json['statusDangerHex'] as String? ?? '#BE3540',
  statusDangerBgHex: json['statusDangerBgHex'] as String? ?? '#FBE0E2',
  statusInfoHex: json['statusInfoHex'] as String? ?? '#00A99A',
  statusCompleteHex: json['statusCompleteHex'] as String? ?? '#79B58A',
  displayFontFamily:
      json['displayFontFamily'] as String? ?? 'Big Shoulders Display',
  bodyFontFamily: json['bodyFontFamily'] as String? ?? 'Manrope',
  monoFontFamily: json['monoFontFamily'] as String? ?? 'JetBrains Mono',
);

Map<String, dynamic> _$AppConfigToJson(AppConfig instance) => <String, dynamic>{
  'brandName': instance.brandName,
  'primaryColorHex': instance.primaryColorHex,
  'logoAssetPath': instance.logoAssetPath,
  'supportEmail': instance.supportEmail,
  'phoneNumber': instance.phoneNumber,
  'viberNumber': instance.viberNumber,
  'market': instance.market,
  'finesCheckEnabled': instance.finesCheckEnabled,
  'facebookLoginEnabled': instance.facebookLoginEnabled,
  'moneyBackGuaranteeEnabled': instance.moneyBackGuaranteeEnabled,
  'paywallHeroAsset': instance.paywallHeroAsset,
  'termsUrl': instance.termsUrl,
  'privacyPolicyUrl': instance.privacyPolicyUrl,
  'copyOverrides': instance.copyOverrides,
  'bannerAdUnitIdAndroid': instance.bannerAdUnitIdAndroid,
  'surfaceBgHex': instance.surfaceBgHex,
  'surfaceBorderHex': instance.surfaceBorderHex,
  'dividerHex': instance.dividerHex,
  'alertBgHex': instance.alertBgHex,
  'alertBorderHex': instance.alertBorderHex,
  'alertFgHex': instance.alertFgHex,
  'statusSuccessHex': instance.statusSuccessHex,
  'statusSuccessBgHex': instance.statusSuccessBgHex,
  'statusWarningHex': instance.statusWarningHex,
  'statusDangerHex': instance.statusDangerHex,
  'statusDangerBgHex': instance.statusDangerBgHex,
  'statusInfoHex': instance.statusInfoHex,
  'statusCompleteHex': instance.statusCompleteHex,
  'displayFontFamily': instance.displayFontFamily,
  'bodyFontFamily': instance.bodyFontFamily,
  'monoFontFamily': instance.monoFontFamily,
};
