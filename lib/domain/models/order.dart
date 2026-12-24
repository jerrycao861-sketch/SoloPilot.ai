import 'session.dart';

/// Income as `assistantIncomePeriods` groups it (src/demo/assistantOrders.ts).
class IncomePeriod {
  const IncomePeriod({
    required this.key,
    required this.label,
    required this.range,
    required this.amount,
    required this.settled,
    required this.pending,
  });

  factory IncomePeriod.fromJson(Json json) => IncomePeriod(
    key: json['key'] as String? ?? '',
    label: json['label'] as String? ?? '',
    range: json['range'] as String? ?? '',
    amount: json['amount'] as String? ?? '',
    settled: [
      for (final i in json['settled'] as List? ?? const [])
        IncomeItem.fromJson(Map<String, dynamic>.from(i as Map)),
    ],
    pending: [
      for (final i in json['pending'] as List? ?? const [])
        IncomeItem.fromJson(Map<String, dynamic>.from(i as Map)),
    ],
  );

  final String key, label, range, amount;
  final List<IncomeItem> settled, pending;
}

class IncomeItem {
  const IncomeItem({
    required this.orderId,
    required this.title,
    required this.taskDate,
    required this.paidAt,
    required this.amount,
    required this.status,
  });

  factory IncomeItem.fromJson(Json json) => IncomeItem(
    orderId: json['orderId'] as String? ?? '',
    title: json['title'] as String? ?? '',
    taskDate: json['taskDate'] as String? ?? '',
    paidAt: json['paidAt'] as String? ?? '',
    amount: (json['amount'] as num?)?.toDouble() ?? 0,
    status: json['status'] as String? ?? '',
  );

  final String orderId, title, taskDate, paidAt, status;
  final double amount;
}
