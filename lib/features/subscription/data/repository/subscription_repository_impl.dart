import 'package:fines_plus/core/services/analytics_events.dart';
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:core_localization/generated/l10n.dart';
import 'package:fines_plus/env/env.dart';
import 'package:fines_plus/features/subscription/data/models/user_subscription.dart';
import 'package:fines_plus/features/subscription/data/repository/subscription_repository.dart';
import 'package:fines_plus/features/subscription/domain/store_offer.dart';
import 'package:fines_plus/features/subscription/presentation/cubit/purchase/purchase_event.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../domain/entities/subscription.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SubscriptionRepository implements ISubscriptionRepository {
  final InAppPurchase _iap;
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
bool _purchaseInProgress = false;

  final _controller = StreamController<PurchaseEvent>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;

  bool _disposed = false;

  /// How long one confirmation from Google Play keeps premium active. Renewed
  /// on every launch while Play still reports the subscription, so a
  /// cancelled, expired or refunded one lapses within this window.
  static const entitlementWindow = Duration(days: 7);

  StreamSubscription<User?>? _authSub;

  SubscriptionRepository(this._iap, this._auth, this._firestore) {
    _initPurchaseListener();
  }

  Future<void> _initPurchaseListener() async {
    try {
      final available = await _iap.isAvailable().timeout(const Duration(seconds: 5));
      if (!available || _disposed) return;
      _purchaseSub = _iap.purchaseStream.listen(
        _onPurchaseUpdated,
        onError: (e, s) {
          FirebaseCrashlytics.instance.recordError(e, s);
          _safeAdd(PurchaseEvent.error(e.toString()));
        },
      );
      if (defaultTargetPlatform == TargetPlatform.android) {
        _authSub = _auth.authStateChanges().listen((user) {
          if (user != null) unawaited(_syncActiveSubscription(user.uid));
        });
      }
    } catch (_) {
      // Billing not available on this device — skip purchase stream
    }
  }

  Future<void> _syncActiveSubscription(String uid) async {
    try {
      final addition = _iap.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
      final response = await addition.queryPastPurchases();
      for (final p in response.pastPurchases) {
        // Restored/owned purchases only: a pending one isn't paid yet.
        if (p.status != PurchaseStatus.purchased) continue;
        await _handleSuccess(p, uid);
        await _completePurchaseSafely(p);
      }
    } catch (e, s) {
      FirebaseCrashlytics.instance.recordError(e, s, reason: 'syncActiveSubscription failed');
    }
  }

  @override
  Stream<PurchaseEvent> get events => _controller.stream;
  Future<void> _showBillingDialog(BuildContext context) async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(S.of(context).purchase_not_available),
        content: Text(S.of(context).create_account),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(S.of(context).close)),
          TextButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              final url = Env.googlePlayUrl;
              if (await canLaunchUrl(Uri.parse(url))) {
                await launchUrl(Uri.parse(url));
              }
            },
            child: Text(S.of(context).open_google_play),
          ),
        ],
      ),
    );
  }

@override
  Future<void> startPurchase(SubscriptionPlan plan, {ProductDetails? product, BuildContext? context}) async {
    if (_disposed || _purchaseInProgress) return;

    final available = await _iap.isAvailable();
    if (!available) {
      if (context != null) {
        await _showBillingDialog(context);
        return;
      }
      throw Exception(S.current.create_account);
    }

    _purchaseInProgress = true;

    try {
      // Re-check availability right before launching to catch cases where the
      // billing client disconnected between the outer isAvailable() call and now.
      final stillAvailable = await _iap.isAvailable();
      if (!stillAvailable) {
        throw Exception('Billing service disconnected');
      }

      var selected = product;
      if (selected == null) {
        final response = await _iap.queryProductDetails({plan.id});
        selected = StoreOffer.fromProducts(response.productDetails)[plan.id]?.product;
        if (selected == null) {
          FirebaseCrashlytics.instance.log('Product not found: ${plan.id}, errors: ${response.error}');
          AnalyticsEvents.purchaseFailed('store_unavailable');
          _safeAdd(PurchaseEvent.error('store_unavailable'));
          return;
        }
      }

      final success = await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: selected),
      );
      if (!success) {
        FirebaseCrashlytics.instance.log('buyNonConsumable returned false for ${plan.id}');
        AnalyticsEvents.purchaseFailed('launch_failed');
        _safeAdd(PurchaseEvent.error('launch_failed'));
      }
    } catch (e, s) {
      FirebaseCrashlytics.instance.recordError(e, s);
      rethrow;
    } finally {
      _purchaseInProgress = false;
    }
  }


  @override
  Future<void> restorePurchases() async {
    if (_disposed) return;
    await _iap.restorePurchases();
  }

  @override
  Future<List<SubscriptionPlan>> getAvailablePlans() async {
    final snapshot = await _firestore.collection('subscription_plans').get();

    return snapshot.docs.map((e) => SubscriptionPlan.fromJson(e.data())).toList();
  }

  @override
  Future<UserSubscription> loadUserSubscription(String ownerId) async {
    final doc = await _firestore.collection('users').doc(ownerId).get();
    if (!doc.exists) return UserSubscription.empty();
    return UserSubscription.fromJson(doc.data()!);
  }

  Future<void> _onPurchaseUpdated(List<PurchaseDetails> purchases) async {
    if (_disposed) return;

    for (final p in purchases) {
      try {
        FirebaseCrashlytics.instance.log('Purchase update: ${p.productID}, status: ${p.status}');

        if (p.status == PurchaseStatus.pending) {
          // Pending purchase blocks new billing flows — surface it as a soft error
          // so the UI resets and the user can try again when payment clears.
          FirebaseCrashlytics.instance.log('Purchase pending: ${p.productID}');
          AnalyticsEvents.purchaseFailed('pending');
          _safeAdd(PurchaseEvent.error('pending'));
          continue;
        }

        if (p.status == PurchaseStatus.error) {
          AnalyticsEvents.purchaseFailed('store_error');
          _safeAdd(PurchaseEvent.error(p.error?.message));
          await _completePurchaseSafely(p);
          continue;
        }

        if (p.status == PurchaseStatus.canceled) {
          // Must emit an event so PurchaseCubit resets _inProgress and the
          // buy button becomes tappable again.
          AnalyticsEvents.purchaseFailed('canceled');
          _safeAdd(PurchaseEvent.error('canceled'));
          await _completePurchaseSafely(p);
          continue;
        }

        if (p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored) {
          final user = _auth.currentUser;
          if (user != null) {
            await _handleSuccess(p, user.uid);
            // A restore is not a sale.
            if (p.status == PurchaseStatus.purchased) {
              AnalyticsEvents.purchaseSucceeded(p.productID);
            }
            _safeAdd(PurchaseEvent.success());
          }
          await _completePurchaseSafely(p);
        }
      } catch (e, s) {
        // Left uncompleted on purpose: [_syncActiveSubscription] retries on
        // the next launch, and Play refunds a purchase nobody acknowledged.
        FirebaseCrashlytics.instance.recordError(e, s);
        AnalyticsEvents.purchaseFailed('processing_error');
        _safeAdd(PurchaseEvent.error(e.toString()));
      }
    }
  }

  Future<void> _completePurchaseSafely(PurchaseDetails p) async {
    if (!p.pendingCompletePurchase) return;
    try {
      await _iap.completePurchase(p);
    } catch (e, s) {
      FirebaseCrashlytics.instance.recordError(e, s, reason: 'completePurchase failed');
    }
  }

  Future<void> _handleSuccess(PurchaseDetails p, String uid) async {
    // Play doesn't expose the expiry to the client, see [entitlementWindow].
    // iOS has no such re-check yet and keeps the plan's nominal length.
    final months = p.productID == 'sub_quarter' ? 3 : 12;
    final endDate = DateTime.now().add(
      defaultTargetPlatform == TargetPlatform.android ? entitlementWindow : Duration(days: months * 30),
    );

    await _firestore.collection('users').doc(uid).set({
      'isSubscribed': true,
      'subscriptionEndDate': endDate,
      // Read only by app versions where just the yearly plan removed ads.
      'adFree': true,
    }, SetOptions(merge: true));
  }

  void _safeAdd(PurchaseEvent event) {
    if (!_disposed && !_controller.isClosed) {
      _controller.add(event);
    }
  }

  void dispose() {
    _disposed = true;
    _purchaseSub?.cancel();
    _authSub?.cancel();
    _controller.close();
  }

  @override
  Future<void> buySubscription(String ownerId, SubscriptionPlan plan) async {
    await startPurchase(plan);
  }
}
