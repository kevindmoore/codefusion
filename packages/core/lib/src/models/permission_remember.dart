/// What the Host saves when the user answers a permission prompt.
enum PermissionRemember {
  /// Applies to this one request only.
  none,

  /// Saves a rule for this exact command or path.
  exact,

  /// Saves the broader rule the Host suggested, e.g. `Bash(python3 -c *)`.
  broad,
}
