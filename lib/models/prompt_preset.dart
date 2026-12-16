class PromptPreset {
  const PromptPreset({
    required this.id,
    required this.name,
    required this.body,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
  });

  factory PromptPreset.fromMap(Map<String, Object?> m) => PromptPreset(
        id: m['id']! as String,
        name: m['name']! as String,
        body: m['body']! as String,
        sortOrder: m['sort_order']! as int,
        createdAt: m['created_at']! as int,
        updatedAt: m['updated_at']! as int,
      );

  final String id;
  final String name;
  final String body;
  final int sortOrder;
  final int createdAt;
  final int updatedAt;
}
