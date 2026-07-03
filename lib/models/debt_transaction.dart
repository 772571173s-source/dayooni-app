class DebtTransaction {
  final String id;
  final String entityId;
  final String type;
  final double amount;
  final String? note;
  final String createdAt;

  DebtTransaction({
    required this.id,
    required this.entityId,
    required this.type,
    required this.amount,
    this.note,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'entity_id': entityId,
      'type': type,
      'amount': amount,
      'note': note,
      'created_at': createdAt,
    };
  }

  factory DebtTransaction.fromMap(Map<String, dynamic> map) {
    return DebtTransaction(
      id: map['id'] as String,
      entityId: map['entity_id'] as String,
      type: map['type'] as String,
      amount: (map['amount'] as num).toDouble(),
      note: map['note'] as String?,
      createdAt: map['created_at'] as String,
    );
  }

  Map<String, dynamic> toJson() => toMap();

  factory DebtTransaction.fromJson(Map<String, dynamic> json) =>
      DebtTransaction.fromMap(json);
}
