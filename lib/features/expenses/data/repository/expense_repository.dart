import 'package:fines_plus/core/services/analytics_events.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fines_plus/features/expenses/data/models/expense.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';

import 'package:flutter/foundation.dart';

class ExpenseRepository {
  final FirebaseFirestore firestore;

  ExpenseRepository(this.firestore);
  void _assertCarNumber(String carNumber) {
    if (carNumber.isEmpty) {
      throw StateError('ExpenseRepository: carNumber is empty');
    }
  }

 DocumentReference _carDocRef(String carNumber) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('User not logged in');
    return firestore.collection('users').doc(user.uid).collection('cars').doc(carNumber);
  }

  CollectionReference _expensesCollection(String carNumber) {
    _assertCarNumber(carNumber);
  
    return _carDocRef(carNumber).collection('expenses');
  }

Future<DocumentReference> addExpense({required String carNumber, required Expense expense}) async {
    final col = _expensesCollection(carNumber);

    final data = expense.toFirestore();
    data['ownerId'] = FirebaseAuth.instance.currentUser!.uid; 

    final docRef = await col.add(data);
    AnalyticsEvents.firstExpenseAdded();

    debugPrint('Expense saved to Firestore:');
    debugPrint('Car: $carNumber');
    debugPrint('Expense ID: ${docRef.id}');
    debugPrint('Data: $data');

    return docRef;
  }

  Stream<List<Expense>> watchExpenses({required String carNumber, int limit = 1000}) {
    if (carNumber.isEmpty) {
      return const Stream.empty();
    }

    final col = _expensesCollection(carNumber);
    return col
        .orderBy('date', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs.map((d) => Expense.fromFirestore(d.data() as Map<String, dynamic>, id: d.id)).toList(),
        );
  }

Future<List<Expense>> getExpensesOnce({required String carNumber, int limit = 1000}) async {
    if (carNumber.isEmpty) return [];

    final carDoc = await _carDocRef(carNumber).get();

    if (!carDoc.exists) {
      debugPrint('Car doc does not exist yet, skipping expenses load');
      return [];
    }

    try {
      final col = _expensesCollection(carNumber);
      final snap = await col.orderBy('date', descending: true).limit(limit).get();

      return snap.docs.map((d) {
        final data = d.data();
        if (data is! Map<String, dynamic>) {
          throw StateError('Invalid Firestore data for expense ${d.id}');
        }
        return Expense.fromFirestore(data, id: d.id);
      }).toList();


    } catch (e) {
      debugPrint('Firestore Error: $e');
      return [];
    }
  }


  Future<void> updateExpense({
    required String carNumber,
    required String expenseId,
    required Map<String, dynamic> updatedFields,
  }) async {
    if (carNumber.isEmpty) return;

    final col = _expensesCollection(carNumber);
    updatedFields['updatedAt'] = FieldValue.serverTimestamp();
    await col.doc(expenseId).update(updatedFields);
  }

  Future<void> deleteExpense({required String carNumber, required String expenseId}) async {
    if (carNumber.isEmpty) return;

    final col = _expensesCollection(carNumber);
    await col.doc(expenseId).delete();
  }

  Future<void> deleteAllExpenses({required String carNumber}) async {
    if (carNumber.isEmpty) return;

    final col = _expensesCollection(carNumber);
    final query = await col.get();

    if (query.docs.isEmpty) return;

    final batch = firestore.batch();
    for (var doc in query.docs) {
      batch.delete(doc.reference);
    }

    await batch.commit();
  }

  Future<void> deleteExpensesByCategory({required String carNumber, required String category}) async {
    if (carNumber.isEmpty) return;

    final col = _expensesCollection(carNumber);
    final query = await col.where('category', isEqualTo: category).get();

    if (query.docs.isEmpty) return;

    final batch = firestore.batch();
    for (var doc in query.docs) {
      batch.delete(doc.reference);
    }

    await batch.commit();
  }

  Future<Expense?> getLatestExpense({required String carNumber}) async {
    if (carNumber.isEmpty) return null;

    final col = _expensesCollection(carNumber);
    final snap = await col.orderBy('date', descending: true).limit(1).get();

    if (snap.docs.isEmpty) return null;

    final doc = snap.docs.first;
    return Expense.fromFirestore(doc.data() as Map<String, dynamic>, id: doc.id);
  }

Future<void> ensureCarDocument(String carNumber) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || carNumber.isEmpty) return;

    final docRef = firestore.collection('users').doc(user.uid).collection('cars').doc(carNumber);

    try {
      final snap = await docRef.get();

      if (!snap.exists) {
        await docRef.set({
          'ownerId': user.uid,
          'carNumber': carNumber,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } on FirebaseException catch (e, s) {
      FirebaseCrashlytics.instance.recordError(e, s);
    }
  }





}
