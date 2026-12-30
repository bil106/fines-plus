import 'package:core_localization/generated/l10n.dart';
import 'package:design_system/colors/app_colors.dart';
import 'package:design_system/constants/app_borders.dart';
import 'package:design_system/constants/app_spacers.dart';
import 'package:design_system/theme/app_brand_theme.dart';
import 'package:fines_plus/features/subscription/presentation/widgets/paywall_image.dart';
import 'package:flutter/material.dart';

/// What a subscription gives, the same for every plan: no ads. The app's
/// features are free, so none of them is listed as a paid one.
class PaywallFeatureList extends StatelessWidget {
  static const String _iconsDir = 'assets/images/paywall/';

  final Color accent;
  final double hueShift;

  const PaywallFeatureList({super.key, required this.accent, required this.hueShift});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final features = <(String, String)>[
      ('icon_shield', s.paywall_benefit_no_ads),
      ('icon_analytics', s.paywall_benefit_free_features),
      ('icon_service', s.paywall_benefit_support),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.neutreBlanc,
        borderRadius: AppBorders.radius18,
        border: Border.all(color: context.brandTheme.surfaceBorder),
      ),
      child: Column(
        children: [
          for (final feature in features)
            SizedBox(
              height: 30,
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 22,
                    child: PaywallImage(asset: '$_iconsDir${feature.$1}.png', hueShift: hueShift),
                  ),
                  AppSpacers.horizontalMedium,
                  Expanded(
                    child: Text(
                      feature.$2,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink),
                    ),
                  ),
                  Icon(Icons.check, size: 16, color: accent),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
