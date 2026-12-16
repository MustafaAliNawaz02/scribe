/// Turns free text into a safe FTS5 MATCH expression: each whitespace token
/// becomes a quoted prefix match (`"tok"*`), all ANDed. Returns null if empty.
String? buildFtsQuery(String input) {
  final tokens = input
      .split(RegExp(r'\s+'))
      .map((t) => t.replaceAll('"', '').trim())
      .where((t) => t.isNotEmpty)
      .toList();
  if (tokens.isEmpty) return null;
  return tokens.map((t) => '"$t"*').join(' ');
}
