import 'package:fines_plus/features/subscription/data/models/user_subscription.dart';
import 'package:fines_plus/features/subscription/domain/entities/subscription.dart';
import 'package:fines_plus/features/subscription/presentation/cubit/purchase/purchase_event.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

abstract class ISubscriptionRepository {
  Stream<PurchaseEvent> get events;
  Future<List<SubscriptionPlan>> getAvailablePlans();

  /// [product] is the offer the user saw; without it the store is asked again.
  Future<void> startPurchase(SubscriptionPlan plan, {ProductDetails? product});

  Future<void> restorePurchases();
  Future<UserSubscription> loadUserSubscription(String ownerId);
  Future<void> buySubscription(String ownerId, SubscriptionPlan plan);
}
