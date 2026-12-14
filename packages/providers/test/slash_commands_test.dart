import 'package:core/core.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

ProviderTurnRequest _request(String prompt, {String? context}) =>
    ProviderTurnRequest(
      conversationId: 'c1',
      workingDirectory: '/tmp',
      prompt: prompt,
      systemPromptAppend: context,
    );

void main() {
  group('SlashCommand text', () {
    test('finds the command name and its arguments', () {
      expect(SlashCommand.nameOf('/compact'), 'compact');
      expect(SlashCommand.nameOf('  /compact keep tests'), 'compact');
      expect(SlashCommand.argumentsOf('/compact  keep tests '), 'keep tests');
      expect(SlashCommand.nameOf('/prompts:fix x'), 'prompts:fix');
      expect(SlashCommand.argumentsOf('/init'), '');
    });

    test('paths and plain text are not commands', () {
      expect(SlashCommand.nameOf('/usr/bin/env is missing'), isNull);
      expect(SlashCommand.nameOf('please /compact'), isNull);
      expect(SlashCommand.nameOf('/'), isNull);
      expect(SlashCommand.nameOf(''), isNull);
    });
  });

  group('Claude commands', () {
    test('keeps usable commands with their short description', () {
      final list = ClaudeCodeAdapter.parseCommands({
        'commands': [
          {
            'name': 'compact',
            'description': 'Long text',
            'menuDescription': 'Free up context',
            'argumentHint': '<instructions>',
          },
          {'name': 'init', 'description': 'Make CLAUDE.md', 'argumentHint': ''},
          {'name': '__remote-workflow', 'description': 'internal'},
          {'name': 'color', 'description': 'Prompt bar color'},
          {'name': 'agents', 'description': '(removed) Ask Claude'},
          {'name': 'extra-usage', 'description': 'Renamed to /usage-credits'},
          {'name': 'init', 'description': 'duplicate'},
          'not a command',
        ],
      });
      expect(list, const [
        SlashCommand(
          name: 'compact',
          description: 'Free up context',
          argumentHint: '<instructions>',
        ),
        SlashCommand(name: 'init', description: 'Make CLAUDE.md'),
      ]);
    });
  });

  group('ACP commands', () {
    test('reads available_commands_update', () {
      final list = AcpProviderAdapter.parseAvailableCommands({
        'jsonrpc': '2.0',
        'method': 'session/update',
        'params': {
          'sessionId': 's',
          'update': {
            'sessionUpdate': 'available_commands_update',
            'availableCommands': [
              {'name': 'compact', 'description': ' Compact now. '},
              {
                'name': 'goal',
                'description': 'Run until done',
                'input': {'hint': 'the goal'},
              },
              {'name': '', 'description': 'nameless'},
            ],
          },
        },
      });
      expect(list, const [
        SlashCommand(name: 'compact', description: 'Compact now.'),
        SlashCommand(
          name: 'goal',
          description: 'Run until done',
          argumentHint: 'the goal',
        ),
      ]);
    });

    test('other notifications are not command lists', () {
      expect(
        AcpProviderAdapter.parseAvailableCommands({
          'method': 'session/update',
          'params': {
            'update': {'sessionUpdate': 'agent_message_chunk'},
          },
        }),
        isNull,
      );
    });
  });

  group('Codex commands', () {
    test('lists review and init', () async {
      final list = await CodexAdapter().listCommands('/tmp');
      expect(list.map((c) => c.name), ['review', 'init']);
    });

    test('/review alone reviews the uncommitted changes', () {
      final args = CodexAdapter.buildArgs(
        _request('/review', context: 'ctx'),
        lastMessagePath: '/tmp/last.txt',
      );
      expect(args.take(2), ['exec', 'review']);
      expect(args, containsAll(['--json', '--uncommitted']));
      expect(
        args,
        containsAllInOrder(['--output-last-message', '/tmp/last.txt']),
      );
      expect(args.any((a) => a.contains('ctx')), isFalse);
    });

    test('/review with text passes it as review instructions', () {
      final args = CodexAdapter.buildArgs(_request('/review focus on tests'));
      expect(args.take(2), ['exec', 'review']);
      expect(args, isNot(contains('--uncommitted')));
      expect(args.sublist(args.length - 2), ['--', 'focus on tests']);
    });

    test('/init sends the AGENTS.md prompt with any extra text', () {
      final args = CodexAdapter.buildArgs(_request('/init mention Flutter'));
      expect(args.first, 'exec');
      expect(args[1], isNot('review'));
      expect(args.last, '${CodexAdapter.initPrompt}\n\nmention Flutter');
    });

    test('an ordinary prompt is unchanged', () {
      final args = CodexAdapter.buildArgs(_request('fix the bug'));
      expect(args.first, 'exec');
      expect(args.last, 'fix the bug');
      expect(args, isNot(contains('--output-last-message')));
    });
  });
}
