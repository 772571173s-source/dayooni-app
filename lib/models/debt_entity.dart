class DebtEntity {
  final String id;
  final String name;
  final String createdAt;
  final String updatedAt;

  DebtEntity({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  factory DebtEntity.fromMap(Map<String, dynamic> map) {
    return DebtEntity(
      id: map['id'] as String,
      name: map['name'] as String,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }

  Map<String, dynamic> toJson() => toMap();

  factory DebtEntity.fromJson(Map<String, dynamic> json) =>
      DebtEntity.fromMap(json);
}
