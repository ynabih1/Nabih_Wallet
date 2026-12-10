import 'package:flutter/material.dart';
import 'package:wallet/helper/icon.dart';

class Account {
  final String id;
  final String name;
  final AccountType type;
  final double initialBalance;
  final IconData icon;
  final Color color;

  Account({
    required this.id,
    required this.name,
    required this.type,
    required this.initialBalance,
    required this.icon,
    required this.color,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'type': type.toString(),
    'initialBalance': initialBalance,
    'iconName': IconHelper.getIconName(icon),
    'color': color.value,
  };

  factory Account.fromJson(Map<String, dynamic> json) => Account(
    id: json['id'].toString(),
    name: json['name'] ?? '',
    type: AccountType.values.firstWhere(
      (e) => e.toString() == json['type'],
      orElse: () => AccountType.wallet,
    ),
    initialBalance: (json['initialBalance'] as num? ?? 0).toDouble(),
    icon: IconHelper.getIcon(json['iconName'] ?? 'account_balance_wallet'),
    color: Color(json['color'] ?? Colors.teal.value),
  );
}

enum AccountType { wallet, bank, card, savings, investment }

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
  final String accountId;
  final String categoryId;
  final String note;

  Transaction({
    required this.id,
    required this.amount,
    required this.isIncome,
    required this.date,
    required this.accountId,
    required this.categoryId,
    this.note = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'amount': amount,
    'isIncome': isIncome,
    'date': date.toIso8601String(),
    'accountId': accountId,
    'categoryId': categoryId,
    'note': note,
  };

  factory Transaction.fromJson(Map<String, dynamic> json) => Transaction(
    id: json['id'].toString(),
    amount: (json['amount'] as num? ?? 0).toDouble(),
    isIncome: json['isIncome'] ?? false,
    date: DateTime.parse(json['date']),
    accountId: json['accountId'].toString(),
    categoryId: json['categoryId'].toString(),
    note: json['note'] ?? '',
  );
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
  final String? accountId;

  DebtTransaction({
    required this.id,
    required this.debtId,
    required this.amount,
    required this.isPayment,
    required this.date,
    this.note = '',
    this.accountId,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'debtId': debtId,
    'amount': amount,
    'isPayment': isPayment,
    'date': date.toIso8601String(),
    'note': note,
    'accountId': accountId,
  };

  factory DebtTransaction.fromJson(Map<String, dynamic> json) =>
      DebtTransaction(
        id: json['id'].toString(),
        debtId: json['debtId'].toString(),
        amount: (json['amount'] as num? ?? 0).toDouble(),
        isPayment: json['isPayment'] ?? true,
        date: DateTime.parse(json['date']),
        note: json['note'] ?? '',
        accountId: json['accountId']?.toString(),
      );
}