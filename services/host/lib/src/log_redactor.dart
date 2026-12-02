class LogRedactor {
  static final _bearerRegex = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final _skRegex = RegExp(r'sk-[A-Za-z0-9\-_]{12,}');
  static final _envAssignmentRegex = RegExp(
    r'\b([A-Z0-9_]*(?:KEY|TOKEN|SECRET|PASSWORD|CREDENTIAL)[A-Z0-9_]*)\s*=\s*([^\s]+)',
    caseSensitive: false,
  );

  static String redact(String input) {
    var out = input.replaceAll(_bearerRegex, 'Bearer [REDACTED]');
    out = out.replaceAll(_skRegex, '[REDACTED_KEY]');
    out = out.replaceAllMapped(
      _envAssignmentRegex,
      (m) => '${m.group(1)}=[REDACTED]',
    );
    return out;
  }

  static Map<String, String> redactEnvironment(Map<String, String> env) {
    final result = <String, String>{};
    for (final entry in env.entries) {
      final upper = entry.key.toUpperCase();
      final isSensitive =
          upper.contains('KEY') ||
          upper.contains('TOKEN') ||
          upper.contains('SECRET') ||
          upper.contains('PASSWORD');
      result[entry.key] = isSensitive ? '[REDACTED]' : entry.value;
    }
    return result;
  }
}
