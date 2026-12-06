import 'dart:convert';

import 'package:providers/src/acp_permission_input.dart';
import 'package:test/test.dart';

void main() {
  group('AcpPermissionInput', () {
    Map<String, Object?> input(String description) =>
        (jsonDecode(description) as Map).cast<String, Object?>();

    test('execute becomes Bash with the command, not the title', () {
      final r = AcpPermissionInput.fromToolCall({
        'title': 'flutter test',
        'kind': 'execute',
        'rawInput': {'command': 'cd app && flutter test', 'description': 'x'},
      });
      expect(r.toolName, 'Bash');
      expect(input(r.description), {'command': 'cd app && flutter test'});
    });

    test('argv commands run through a shell are unwrapped', () {
      final r = AcpPermissionInput.fromToolCall({
        'kind': 'execute',
        'rawInput': {
          'command': ['bash', '-lc', 'git status'],
        },
      });
      expect(input(r.description)['command'], 'git status');
    });

    test('a command without a kind is still Bash', () {
      final r = AcpPermissionInput.fromToolCall({
        'title': 'flutter test',
        'rawInput': {'command': 'flutter test'},
      });
      expect(r.toolName, 'Bash');
    });

    test('edits and reads become Edit / Read with the file path', () {
      final edit = AcpPermissionInput.fromToolCall({
        'title': 'File lib/a.dart',
        'kind': 'edit',
        'locations': [
          {'path': 'lib/a.dart'},
        ],
      });
      expect(edit.toolName, 'Edit');
      expect(input(edit.description), {'file_path': 'lib/a.dart'});

      final read = AcpPermissionInput.fromToolCall({
        'title': 'Read',
        'kind': 'read',
        'rawInput': {'absolute_path': '/r/lib/b.dart'},
      });
      expect(read.toolName, 'Read');
      expect(input(read.description), {'file_path': '/r/lib/b.dart'});
    });

    test('a move lists its source and destination so both are checked', () {
      final move = AcpPermissionInput.fromToolCall({
        'title': 'Move a.dart',
        'kind': 'move',
        'rawInput': {
          'source': '/repo/lib/a.dart',
          'destination': '/Users/me/.zshrc',
        },
      });
      expect(move.toolName, 'Edit');
      expect(input(move.description), {
        'file_path': '/repo/lib/a.dart',
        'file_paths': ['/Users/me/.zshrc'],
      });

      final fromLocations = AcpPermissionInput.fromToolCall({
        'kind': 'move',
        'locations': [
          {'path': '/repo/a'},
          {'path': '/repo/b'},
        ],
      });
      expect(input(fromLocations.description)['file_paths'], ['/repo/b']);

      // A move whose destination is unknown is not mapped to Edit.
      final oneEnd = AcpPermissionInput.fromToolCall({
        'title': 'Move a.dart',
        'kind': 'move',
        'locations': [
          {'path': '/repo/lib/a.dart'},
        ],
      });
      expect(oneEnd.toolName, isNot('Edit'));
    });

    test('unknown tools keep their title', () {
      final r = AcpPermissionInput.fromToolCall({
        'title': 'Think',
        'kind': 'think',
      });
      expect(r.toolName, 'Think');
    });
  });
}
