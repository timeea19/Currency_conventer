class ConversionRecord {
  final String from;
  final String to;
  final double amount;
  final double result;
  final double rate;
  final DateTime createdAt;

  ConversionRecord({
    required this.from,
    required this.to,
    required this.amount,
    required this.result,
    required this.rate,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'from': from,
      'to': to,
      'amount': amount,
      'result': result,
      'rate': rate,
      'createdAt': createdAt.toUtc(),
    };
  }

  static ConversionRecord fromMap(Map<String, dynamic> map) {
    return ConversionRecord(
      from: map['from'] as String,
      to: map['to'] as String,
      amount: (map['amount'] as num).toDouble(),
      result: (map['result'] as num).toDouble(),
      rate: (map['rate'] as num).toDouble(),
      createdAt: DateTime.parse(map['createdAt'] as String).toUtc(),
    );
  }
}
