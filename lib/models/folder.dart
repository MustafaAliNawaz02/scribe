class Folder {
  const Folder({
    required this.id,
    required this.name,
    required this.color,
    this.vocabularyHint,
    this.defaultLanguage,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Folder.fromMap(Map<String, Object?> m) => Folder(
        id: m['id']! as String,
        name: m['name']! as String,
        color: m['color']! as int,
        vocabularyHint: m['vocabulary_hint'] as String?,
        defaultLanguage: m['default_language'] as String?,
        createdAt: m['created_at']! as int,
        updatedAt: m['updated_at']! as int,
      );

  final String id;
  final String name;
  final int color;
  final String? vocabularyHint;
  final String? defaultLanguage;
  final int createdAt;
  final int updatedAt;
}
