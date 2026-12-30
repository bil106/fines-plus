import 'package:fines_plus/features/subscription/domain/premium_offer_policy.dart';
import 'package:fines_plus/features/subscription/domain/store_offer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

PricingPhaseWrapper _phase(int micros, String period) => PricingPhaseWrapper(
  billingCycleCount: micros == 0 ? 1 : 0,
  billingPeriod: period,
  formattedPrice: micros == 0 ? 'Free' : '\$${micros / 1000000}',
  priceAmountMicros: micros,
  priceCurrencyCode: 'USD',
  recurrenceMode: micros == 0 ? RecurrenceMode.nonRecurring : RecurrenceMode.infiniteRecurring,
);

List<GooglePlayProductDetails> _products(List<List<PricingPhaseWrapper>> offers) =>
    GooglePlayProductDetails.fromProductDetails(
      ProductDetailsWrapper(
        description: '',
        name: '',
        title: '',
        productId: 'yearly_2549',
        productType: ProductType.subs,
        subscriptionOfferDetails: [
          for (final (index, phases) in offers.indexed)
            SubscriptionOfferDetailsWrapper(
              basePlanId: 'base',
              offerId: index == 0 ? null : 'offer$index',
              offerTags: const [],
              offerIdToken: 'token$index',
              pricingPhases: phases,
            ),
        ],
      ),
    );

void main() {
  test('free trial offer wins and shows the recurring price', () {
    final offer = StoreOffer.fromProducts(
      _products([
        [_phase(50000000, 'P1Y')],
        [_phase(0, 'P1W'), _phase(50000000, 'P1Y')],
      ]),
    )['yearly_2549']!;

    expect(offer.trialDays, 7);
    expect(offer.rawPrice, 50);
    expect(offer.price, '\$50.0');
    expect((offer.product as GooglePlayProductDetails).offerToken, 'token1');
  });

  test('no trial is promised when the user is not eligible for one', () {
    final offer = StoreOffer.fromProducts(
      _products([
        [_phase(50000000, 'P1Y')],
      ]),
    )['yearly_2549']!;

    expect(offer.trialDays, 0);
  });

  test('a discounted intro offer is never bought', () {
    final offer = StoreOffer.fromProducts(
      _products([
        [_phase(50000000, 'P1Y')],
        [_phase(10000000, 'P1M'), _phase(50000000, 'P1Y')],
      ]),
    )['yearly_2549']!;

    expect((offer.product as GooglePlayProductDetails).offerToken, 'token0');
  });

  test('non-Google products are passed through without a trial', () {
    final product = ProductDetails(
      id: 'sub_quarter',
      title: '',
      description: '',
      price: '\$20',
      rawPrice: 20,
      currencyCode: 'USD',
    );

    expect(StoreOffer.fromProducts([product])['sub_quarter']!.trialDays, 0);
  });

  test('premium is offered once, only after value was reached', () async {
    SharedPreferences.setMockInitialValues({});
    final policy = PremiumOfferPolicy(await SharedPreferences.getInstance());

    expect(policy.isDue, isFalse);
    await policy.markValueReached();
    expect(policy.isDue, isTrue);
    await policy.markOffered();
    expect(policy.isDue, isFalse);
  });
}
