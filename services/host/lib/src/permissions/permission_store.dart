import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/permissions/default_protected_rules.dart';
import 'package:core/core.dart';

/// CodeFusion's own permission record, kept as human-editable JSON in
/// `~/.codefusion/permissions.json`:
///
/// ```json
/// { "protected": ["Bash(rm -rf ~)", ...], "rules": [{ "pattern": ... }] }
/// ```
///
/// `protected` rules are refused without a prompt. `rules` are the user's
/// saved "Always allow" and "Always deny" answers. Nothing here is written to
/// a provider's own settings files. A `null` [file] keeps everything in
/// memory (tests).
class PermissionStore {
  PermissionStore(this.file);

  final File? file;
  List<String>? _protected;
  List<PermissionRule>? _rules;

  Future<List<String>> protectedRules() async {
    await _load();
    return List.unmodifiable(_protected!);
  }

  Future<List<PermissionRule>> allRules() async {
    await _load();
    return List.unmodifiable(_rules!);
  }

  /// Rules for [projectId] plus rules that apply to every project.
  Future<List<PermissionRule>> rulesFor(String? projectId) async {
    final rules = await allRules();
    return [
      for (final r in rules)
        if (r.projectId == null || r.projectId == projectId) r,
    ];
  }

  /// Saves [rule], replacing an earlier answer for the same pattern and
  /// project so a rule can be flipped between allow and deny.
  Future<void> add(PermissionRule rule) async {
    await _load();
    _rules = [
      for (final r in _rules!)
        if (!(r.pattern == rule.pattern && r.projectId == rule.projectId)) r,
      rule,
    ];
    await _save();
  }

  Future<bool> delete(String id) async {
    await _load();
    final before = _rules!.length;
    _rules = [
      for (final r in _rules!)
        if (r.id != id) r,
    ];
    if (_rules!.length == before) return false;
    await _save();
    return true;
  }

  Future<void> _load() async {
    if (_rules != null) return;
    final f = file;
    if (f == null || !await f.exists()) {
      _protected = List.of(defaultProtectedRules);
      _rules = [];
      await _save();
      return;
    }
    try {
      final json = (jsonDecode(await f.readAsString()) as Map)
          .cast<String, Object?>();
      final protectedList = json['protected'];
      _protected = protectedList is List
          ? protectedList.whereType<String>().toList()
          : List.of(defaultProtectedRules);
      _rules = [
        for (final r in (json['rules'] as List?) ?? const [])
          PermissionRule.fromJson((r as Map).cast<String, Object?>()),
      ];
    } catch (e) {
      // A damaged file must not silently drop the protected list. The next
      // save replaces it, so keep the user's copy (and their rules) first.
      final backup = await _backUp(f);
      stderr.writeln(
        'CodeFusion: unreadable ${f.path}, using defaults '
        '(original kept at $backup): $e',
      );
      _protected = List.of(defaultProtectedRules);
      _rules = [];
    }
  }

  /// Copies [f] to `<name>.bak` (or `<name>.<time>.bak` if that exists) and
  /// returns the backup path.
  Future<String> _backUp(File f) async {
    var path = '${f.path}.bak';
    if (await File(path).exists()) {
      path = '${f.path}.${DateTime.now().millisecondsSinceEpoch}.bak';
    }
    await f.copy(path);
    if (!Platform.isWindows) {
      await Process.run('chmod', ['600', path], runInShell: false);
    }
    return path;
  }

  Future<void> _save() async {
    final f = file;
    if (f == null) return;
    await f.parent.create(recursive: true);
    if (!await f.exists()) await f.create();
    if (!Platform.isWindows) {
      await Process.run('chmod', ['600', f.path], runInShell: false);
    }
    await f.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'protected': _protected,
        'rules': [for (final r in _rules!) r.toJson()],
      }),
    );
  }
}
