import 'dart:convert';

import 'package:fines_plus/features/expenses/data/models/expense.dart';
import 'package:fines_plus/features/expenses/data/models/service_record.dart';
import 'package:fines_plus/features/expenses/data/models/tuning_record.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const place = 'Bosch Car Service, Kyiv';

  test('a service record keeps its place through Firestore and local storage', () {
    final record = ServiceRecord(
      serviceName: 'Oil change',
      cost: 1500,
      date: '10.12.2026',
      mileage: 120000,
      currency: 'UAH',
      place: place,
    );

    final stored = record.toExpense('owner').toFirestore(isNew: true);
    final loaded = ServiceRecord.fromExpense(Expense.fromFirestore(stored, id: 'doc'));
    final cached = ServiceRecord.fromJson(jsonDecode(jsonEncode(record.toJson())));

    expect(loaded.place, place);
    expect(cached.place, place);
  });

  test('a tuning record keeps its place through Firestore', () {
    final record = TuningRecord(
      tuningName: 'Tint',
      cost: 3000,
      date: DateTime(2026, 12, 10),
      mileage: 120000,
      currency: 'UAH',
      place: place,
    );

    final stored = record.toExpense('owner').toFirestore(isNew: true);
    final loaded = TuningRecord.fromExpense(Expense.fromFirestore(stored, id: 'doc'));

    expect(loaded.place, place);
  });

  test('records saved before the place field load without one', () {
    final loaded = ServiceRecord.fromJson({
      'serviceName': 'Brakes',
      'cost': 900,
      'date': '01.02.2025',
      'mileage': 90000,
      'currency': 'UAH',
    });

    expect(loaded.place, isNull);
  });
}
