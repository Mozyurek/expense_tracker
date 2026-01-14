import 'package:flutter/material.dart';

enum Category {
  yemek,
  eglence,
  ulasim,
  diger,
}

/// Icons for each category
const categoryIcons = {
  Category.yemek: Icons.restaurant,
  Category.eglence: Icons.movie,
  Category.ulasim: Icons.directions_car,
  Category.diger: Icons.category,
};

/// English labels for UI
extension CategoryX on Category {
  String get label {
    switch (this) {
      case Category.yemek:
        return 'Food';
      case Category.eglence:
        return 'Entertainment';
      case Category.ulasim:
        return 'Transport';
      case Category.diger:
        return 'Other';
    }
  }
}

class Expense {
  Expense({
    String? id,
    required this.title,
    required this.amount,
    required this.date,
    required this.category,
  }) : id = id ?? DateTime.now().microsecondsSinceEpoch.toString();

  final String id;
  final String title;
  final double amount;
  final DateTime date;
  final Category category;

  /// Hive save
  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'amount': amount,
        'date': date.toIso8601String(),
        'category': category.name,
      };

  /// Hive load
  static Expense fromMap(Map map) => Expense(
        id: map['id'] as String,
        title: map['title'] as String,
        amount: (map['amount'] as num).toDouble(),
        date: DateTime.parse(map['date'] as String),
        category: Category.values.firstWhere(
          (c) => c.name == map['category'],
          orElse: () => Category.diger,
        ),
      );
}
