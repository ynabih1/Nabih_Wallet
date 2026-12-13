import 'package:flutter/material.dart';
import 'package:wallet/helper/icon.dart';

class Category {
  final String id;
  final String name;
  final IconData icon;
  final Color color;
  final bool isExpense;
  final bool isDeletable;

  Category({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.isExpense,
    this.isDeletable = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'iconName': IconHelper.getIconName(icon),
        'color': color.value,
        'isExpense': isExpense,
        'isDeletable': isDeletable,
      };

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json['id'].toString(),
        name: json['name'] ?? '',
        icon: IconHelper.getIcon(json['iconName'] ?? 'more_horiz'),
        color: Color(json['color'] ?? Colors.grey.value),
        isExpense: json['isExpense'] ?? true,
        isDeletable: json['isDeletable'] ?? true,
      );
}

class Transaction {
  final String id;
  final double amount;
  final bool isIncome;
  final DateTime date;
  final String categoryId;
  final String note;
  final bool isLegacyTransfer;

  Transaction({
    required this.id,
    required this.amount,
    required this.isIncome,
    required this.date,
    required this.categoryId,
    this.note = '',
    this.isLegacyTransfer = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'isIncome': isIncome,
        'date': date.toIso8601String(),
        'categoryId': categoryId,
        'note': note,
        if (isLegacyTransfer) 'isLegacyTransfer': true,
      };

  factory Transaction.fromJson(Map<String, dynamic> json) {
    final id = json['id'].toString();
    final isLegacy = json['isLegacyTransfer'] == true ||
        id.endsWith('_out') ||
        id.endsWith('_in');
    return Transaction(
      id: id,
      amount: (json['amount'] as num? ?? 0).toDouble(),
      isIncome: json['isIncome'] ?? false,
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      categoryId: json['categoryId']?.toString() ?? '',
      note: json['note'] ?? '',
      isLegacyTransfer: isLegacy,
    );
  }
}

enum DebtType { personal, loan, card, installment, business }

class Debt {
  final String id;
  final String name;
  final DebtType type;
  final double initialAmount;
  final IconData icon;
  final Color color;

  Debt({
    required this.id,
    required this.name,
    required this.type,
    required this.initialAmount,
    required this.icon,
    required this.color,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.toString(),
        'initialAmount': initialAmount,
        'iconName': IconHelper.getIconName(icon),
        'color': color.value,
      };

  factory Debt.fromJson(Map<String, dynamic> json) => Debt(
        id: json['id'].toString(),
        name: json['name'] ?? '',
        type: DebtType.values.firstWhere(
          (e) => e.toString() == json['type'],
          orElse: () => DebtType.personal,
        ),
        initialAmount: (json['initialAmount'] as num? ?? 0).toDouble(),
        icon: IconHelper.getIcon(json['iconName'] ?? 'payments'),
        color: Color(json['color'] ?? Colors.teal.value),
      );
}

class DebtTransaction {
  final String id;
  final String debtId;
  final double amount;
  final bool isPayment;
  final DateTime date;
  final String note;

  DebtTransaction({
    required this.id,
    required this.debtId,
    required this.amount,
    required this.isPayment,
    required this.date,
    this.note = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'debtId': debtId,
        'amount': amount,
        'isPayment': isPayment,
        'date': date.toIso8601String(),
        'note': note,
      };

  factory DebtTransaction.fromJson(Map<String, dynamic> json) =>
      DebtTransaction(
        id: json['id'].toString(),
        debtId: json['debtId'].toString(),
        amount: (json['amount'] as num? ?? 0).toDouble(),
        isPayment: json['isPayment'] ?? true,
        date:
            DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
        note: json['note'] ?? '',
      );
}
