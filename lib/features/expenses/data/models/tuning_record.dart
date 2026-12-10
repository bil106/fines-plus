import 'package:fines_plus/features/expenses/data/models/expense.dart';
import 'package:fines_plus/features/expenses/data/models/expense_category.dart';
import 'package:json_annotation/json_annotation.dart';

part 'tuning_record.g.dart';

@JsonSerializable()
class TuningRecord {
  final String? id;
  final String tuningName;
  final double cost;
  final DateTime date;
  final int mileage;
  final String currency; 

  /// Where the work was done (station name and address), if picked.
  final String? place;

  TuningRecord({
    this.id,
    required this.tuningName,
    required this.cost,
    required this.date,
    required this.mileage,
    required this.currency,
    this.place,
  });

  
  factory TuningRecord.fromJson(Map<String, dynamic> json) => _$TuningRecordFromJson(json);

  Map<String, dynamic> toJson() => _$TuningRecordToJson(this);

 
  factory TuningRecord.fromExpense(Expense expense) {
    return TuningRecord(
      id: expense.id,
      tuningName: expense.comment ?? 'Tuning',
      cost: expense.amount.toDouble(),
      date: expense.date,
      mileage: expense.mileage ?? 0,
      currency: expense.currency.isNotEmpty ? expense.currency : "UAH", 
      place: expense.place,
    );
  }


  Expense toExpense(String ownerId) => Expense(
    id: id,
    date: date,
    amount: cost,
    category: ExpenseCategory.tuning,
    mileage: mileage,
    comment: tuningName,
    ownerId: ownerId,
    currency: currency, 
    place: place,
  );
}
