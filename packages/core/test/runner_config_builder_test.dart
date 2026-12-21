import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  group('RunnerArgs', () {
    test('quotes group words and are removed', () {
      expect(RunnerArgs.split(r'''run  --name "my app" 'a b' x\y'''), [
        'run',
        '--name',
        'my app',
        'a b',
        r'x\y',
      ]);
      expect(RunnerArgs.split('  '), isEmpty);
      expect(RunnerArgs.split('""'), ['']);
    });

    test('join and split round-trip', () {
      const args = ['serve', 'my dir', 'say "hi"', r'C:\tmp', ''];
      expect(RunnerArgs.split(RunnerArgs.join(args)), args);
    });
  });

  group('RunnerConfigBuilder', () {
    const flutter = {
      'targetDevice': 'emulator-5554',
      'entryPoint': 'lib/main_dev.dart',
      'mode': 'profile',
      'flavor': 'dev',
      'dartDefines': 'API=https://x "GREETING=hello there"',
      'dartDefineFiles': 'env/dev.json "env/my keys.env"',
      'environment': 'JAVA_HOME=/opt/jdk',
    };

    test('builds a machine-mode flutter run and reads it back', () {
      final r = RunnerConfigBuilder.build(
        id: 'r1',
        projectId: 'p1',
        moduleId: 'flutter',
        name: 'Dev',
        values: flutter,
        projectRoot: '/src/app',
      );
      expect(r.executable, 'flutter');
      expect(r.arguments, [
        'run',
        '--machine',
        '-d',
        'emulator-5554',
        '--profile',
        '-t',
        'lib/main_dev.dart',
        '--flavor',
        'dev',
        '--dart-define=API=https://x',
        '--dart-define=GREETING=hello there',
        '--dart-define-from-file=env/dev.json',
        '--dart-define-from-file=env/my keys.env',
      ]);
      expect(r.workingDirectory, '/src/app');
      expect(r.environment, {'JAVA_HOME': '/opt/jdk'});
      expect(RunnerConfigBuilder.valuesOf(r), flutter);
    });

    test('a define file typed in Dart Defines reads back as a file', () {
      final r = RunnerConfigBuilder.build(
        id: 'r2',
        projectId: 'p1',
        moduleId: 'flutter',
        name: 'Old',
        values: {'dartDefines': 'A=1 --dart-define-from-file=env/a.env'},
      );
      expect(
        r.arguments,
        containsAllInOrder([
          '--dart-define=A=1',
          '--dart-define-from-file=env/a.env',
        ]),
      );
      final values = RunnerConfigBuilder.valuesOf(r);
      expect(values['dartDefines'], 'A=1');
      expect(values['dartDefineFiles'], 'env/a.env');
    });

    test('a web runner fills in the port and gives it back as {port}', () {
      final values = {
        'executable': 'npx',
        'arguments': 'vite --port {port} --strictPort',
        'port': '5173',
        'environment': 'NODE_ENV=development',
        'workingDirectory': '/src/site',
      };
      final r = RunnerConfigBuilder.build(
        id: 'w1',
        projectId: 'p1',
        moduleId: 'web',
        name: 'Site',
        values: values,
      );
      expect(r.arguments, ['vite', '--port', '5173', '--strictPort']);
      expect(r.environment, {'NODE_ENV': 'development', 'PORT': '5173'});
      expect(RunnerConfigBuilder.valuesOf(r), values);
    });

    test('a custom runner keeps quoted arguments and defaults its folder', () {
      final r = RunnerConfigBuilder.build(
        id: 'c1',
        projectId: 'p1',
        moduleId: 'custom',
        name: 'Script',
        values: {
          'executable': 'dart',
          'arguments': 'run "tool/my script.dart"',
        },
        projectRoot: '/src/app',
      );
      expect(r.arguments, ['run', 'tool/my script.dart']);
      expect(r.workingDirectory, '/src/app');
      expect(
        RunnerConfigBuilder.valuesOf(r)['arguments'],
        'run "tool/my script.dart"',
      );
    });

    test('lists required fields that are empty', () {
      const module = DevelopmentModuleDefinition(
        id: 'custom',
        name: 'Custom',
        description: '',
        fields: [
          ModuleFieldSchema(
            key: 'executable',
            label: 'Executable',
            type: ModuleFieldType.text,
            required: true,
          ),
          ModuleFieldSchema(
            key: 'arguments',
            label: 'Arguments',
            type: ModuleFieldType.argumentList,
          ),
        ],
      );
      expect(
        RunnerConfigBuilder.missingRequired(module, {
          'executable': '  ',
        }).map((f) => f.key),
        ['executable'],
      );
      expect(
        RunnerConfigBuilder.missingRequired(module, {'executable': 'npm'}),
        isEmpty,
      );
    });

    test('environment text ignores pairs without a name', () {
      expect(RunnerConfigBuilder.parseEnvironment('A=1 =2 B "C=x y"'), {
        'A': '1',
        'C': 'x y',
      });
    });
  });
}
