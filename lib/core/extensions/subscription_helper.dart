import 'package:cloud_firestore/cloud_firestore.dart';

class SubscriptionHelper {
  /// Every paid plan removes ads, so this is also "are ads hidden".
  static Future<bool> isUserSubscribed(String uid) async {
    final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
    final end = (doc.data()?['subscriptionEndDate'] as Timestamp?)?.toDate();
    return end != null && end.isAfter(DateTime.now());
  }
}
