/// Returns [v] if present and non-empty, otherwise records a "not set"
/// problem and returns an empty string.
String requiredValue(String? v, String name, List<String> problems) {
  if (v == null || v.isEmpty) {
    problems.add('$name is not set');
    return '';
  }
  return v;
}

/// Validates that [v] is a 64-char hex string, recording a problem and
/// returning an empty string otherwise.
String parseHex64(String? v, String name, List<String> problems) {
  final s = requiredValue(v, name, problems);
  if (s.isNotEmpty && !RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(s)) {
    problems.add('$name must be 64 hex chars, got "${clipForMessage(s)}"');
    return '';
  }
  return s;
}

/// Parses [v] as a required TCP/UDP port in 1..65535, recording a problem
/// and returning 0 when invalid.
int parsePort(String? v, String name, List<String> problems) {
  final s = requiredValue(v, name, problems);
  if (s.isEmpty) {
    return 0;
  }
  final p = int.tryParse(s);
  if (p == null || p < 1 || p > 65535) {
    problems.add('$name must be an integer in 1..65535, got "$s"');
    return 0;
  }
  return p;
}

/// Parses [v] as an optional port; returns null when unset and records a
/// problem when set but out of the 1..65535 range.
int? parseOptionalPort(String? v, String name, List<String> problems) {
  if (v == null || v.isEmpty) {
    return null;
  }
  final p = int.tryParse(v);
  if (p == null || p < 1 || p > 65535) {
    problems.add(
      '$name, when set, must be an integer in 1..65535, '
      'got "$v"',
    );
    return null;
  }
  return p;
}

/// Splits [v] into trimmed relay URLs, recording a problem for any entry
/// that is not a `wss://` URL.
List<String> parseRelays(String? v, List<String> problems) {
  final s = requiredValue(v, 'NOSTR_RELAYS', problems);
  if (s.isEmpty) {
    return const [];
  }
  final urls = s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty);
  final bad = urls.where((u) => !u.startsWith('wss://')).toList();
  if (bad.isNotEmpty) {
    problems.add(
      'NOSTR_RELAYS must be comma-separated wss:// URLs; '
      'offending: ${bad.join(', ')}',
    );
  }
  return urls.toList();
}

/// Truncates [s] to 12 chars with an ellipsis for compact error messages.
String clipForMessage(String s) =>
    s.length <= 12 ? s : '${s.substring(0, 12)}…';
