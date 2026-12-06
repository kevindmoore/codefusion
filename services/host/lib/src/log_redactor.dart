class LogRedactor {
  static final _bearerRegex = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final _basicRegex = RegExp(
    r'\b(Authorization\s*:\s*Basic)\s+[A-Za-z0-9+/=._-]+',
    caseSensitive: false,
  );
  static final _skRegex = RegExp(r'sk-[A-Za-z0-9\-_]{12,}');

  /// Well-known token formats: GitHub (`ghp_`, `gho_`, `ghu_`, `ghs_`,
  /// `ghr_`, `github_pat_`), AWS access key ids, Slack bot/user tokens.
  static final _knownTokenRegex = RegExp(
    r'\b(?:gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|'
    r'AKIA[0-9A-Z]{16}|xox[bpae]-[A-Za-z0-9-]{10,})',
  );
  static final _envAssignmentRegex = RegExp(
    r'\b([A-Z0-9_]*(?:KEY|TOKEN|SECRET|PASSWORD|CREDENTIAL)[A-Z0-9_]*)\s*=\s*([^\s]+)',
    caseSensitive: false,
  );

  /// `"api_key": "value"` and similar JSON fields.
  static final _jsonFieldRegex = RegExp(
    r'"([A-Za-z0-9_.-]*(?:key|token|secret|password|passwd|credential)'
    r'[A-Za-z0-9_.-]*)"\s*:\s*"(?:[^"\\]|\\.)*"',
    caseSensitive: false,
  );

  /// `user:password@` in a URL such as `https://u:p@host/`.
  static final _urlUserInfoRegex = RegExp(
    r'\b([a-z][a-z0-9+.-]*://)[^/\s:@]+:[^/\s@]+@',
    caseSensitive: false,
  );

  /// `curl -u user:pass` / `--user user:pass`.
  static final _userFlagRegex = RegExp(
    r'''(\s|^)(-u|--user)(\s+|=)(['"]?)[^\s'"]+:[^\s'"]+\4''',
  );

  static String redact(String input) {
    var out = input.replaceAll(_bearerRegex, 'Bearer [REDACTED]');
    out = out.replaceAllMapped(_basicRegex, (m) => '${m.group(1)} [REDACTED]');
    out = out.replaceAll(_skRegex, '[REDACTED_KEY]');
    out = out.replaceAll(_knownTokenRegex, '[REDACTED_KEY]');
    out = out.replaceAllMapped(
      _jsonFieldRegex,
      (m) => '"${m.group(1)}": "[REDACTED]"',
    );
    out = out.replaceAllMapped(
      _urlUserInfoRegex,
      (m) => '${m.group(1)}[REDACTED]@',
    );
    out = out.replaceAllMapped(
      _userFlagRegex,
      (m) => '${m.group(1)}${m.group(2)}${m.group(3)}[REDACTED]',
    );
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
