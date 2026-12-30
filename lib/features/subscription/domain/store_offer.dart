import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

/// The one store offer of a subscription that is both shown on the paywall and
/// bought, so the store dialog never differs from what was promised.
class StoreOffer {
  /// Passed to the store on purchase; on Android it carries the offer token.
  final ProductDetails product;

  /// Recurring price, i.e. what is charged after any free trial.
  final String price;
  final double rawPrice;

  /// Free trial the store grants to this user; 0 when there is none.
  final int trialDays;

  const StoreOffer({required this.product, required this.price, required this.rawPrice, this.trialDays = 0});

  String get currencyCode => product.currencyCode;

  /// One offer per product id. Google Play returns an entry per base plan and
  /// per offer the user is eligible for: a free trial wins over the plain base
  /// plan, and offers with a discounted paid intro are skipped because the
  /// paywall can't describe them.
  static Map<String, StoreOffer> fromProducts(List<ProductDetails> products) {
    final offers = <String, StoreOffer>{};
    for (final product in products) {
      final offer = _fromProduct(product);
      if (offer == null) continue;
      final current = offers[offer.product.id];
      if (current == null || offer.trialDays > current.trialDays) offers[offer.product.id] = offer;
    }
    return offers;
  }

  static StoreOffer? _fromProduct(ProductDetails product) {
    // StoreKit doesn't tell whether this user is still eligible for an intro
    // offer, so no trial is promised outside Google Play.
    final index = product is GooglePlayProductDetails ? product.subscriptionIndex : null;
    if (product is! GooglePlayProductDetails || index == null) {
      return StoreOffer(product: product, price: product.price, rawPrice: product.rawPrice);
    }

    final phases = product.productDetails.subscriptionOfferDetails![index].pricingPhases;
    final recurring = phases.last;
    var trialDays = 0;
    for (final phase in phases.take(phases.length - 1)) {
      if (phase.priceAmountMicros != 0) return null;
      trialDays += periodDays(phase) * (phase.billingCycleCount < 1 ? 1 : phase.billingCycleCount);
    }
    return StoreOffer(
      product: product,
      price: recurring.formattedPrice,
      rawPrice: recurring.priceAmountMicros / 1000000,
      trialDays: trialDays,
    );
  }

  /// Days in an ISO 8601 billing period such as `P7D`, `P1W` or `P1M`.
  static int periodDays(PricingPhaseWrapper phase) => daysInPeriod(phase.billingPeriod);

  static int daysInPeriod(String period) {
    const daysPerUnit = {'D': 1, 'W': 7, 'M': 30, 'Y': 365};
    var days = 0;
    for (final match in RegExp(r'(\d+)([DWMY])').allMatches(period)) {
      days += int.parse(match.group(1)!) * daysPerUnit[match.group(2)]!;
    }
    return days;
  }
}
