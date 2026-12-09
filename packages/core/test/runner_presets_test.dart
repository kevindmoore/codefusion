import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  /// Builds a runner from [values], checks its command, and checks that
  /// editing it later shows the same values.
  RunnerConfig roundTrip(
    String moduleId,
    Map<String, String> values,
    String executable,
    List<String> arguments,
  ) {
    final r = RunnerConfigBuilder.build(
      id: 'r1',
      projectId: 'p1',
      moduleId: moduleId,
      name: 'Run',
      values: values,
      projectRoot: '/src/app',
    );
    expect(r.executable, executable);
    expect(r.arguments, arguments);
    final back = RunnerConfigBuilder.valuesOf(r);
    for (final e in values.entries) {
      expect(back[e.key], e.value, reason: e.key);
    }
    return r;
  }

  group('Node.js script', () {
    test('npm passes extra arguments after --, and fills the port', () {
      final r = roundTrip(
        'node',
        {
          'packageManager': 'npm',
          'script': 'dev',
          'arguments': '--host --port {port}',
          'port': '5173',
        },
        'npm',
        ['run', 'dev', '--', '--host', '--port', '5173'],
      );
      expect(r.environment['PORT'], '5173');
      expect(r.workingDirectory, '/src/app');
    });

    test('pnpm, yarn and bun take arguments directly', () {
      for (final pm in ['pnpm', 'yarn', 'bun']) {
        roundTrip(
          'node',
          {'packageManager': pm, 'script': 'start', 'arguments': '--watch'},
          pm,
          ['run', 'start', '--watch'],
        );
      }
    });

    test('no extra arguments, no --', () {
      roundTrip(
        'node',
        {'packageManager': 'npm', 'script': 'dev', 'arguments': ''},
        'npm',
        ['run', 'dev'],
      );
    });
  });

  test('Docker Compose: file, rebuild and chosen services', () {
    roundTrip(
      'docker-compose',
      {
        'composeFile': 'docker/dev.yaml',
        'rebuild': 'true',
        'services': 'api db',
      },
      'docker',
      ['compose', '-f', 'docker/dev.yaml', 'up', '--build', 'api', 'db'],
    );
    roundTrip(
      'docker-compose',
      {'composeFile': '', 'rebuild': 'false', 'services': ''},
      'docker',
      ['compose', 'up'],
    );
  });

  test('Python: interpreter from a virtual environment and the port', () {
    roundTrip(
      'python',
      {
        'interpreter': '.venv/bin/python',
        'arguments': 'manage.py runserver {port}',
        'port': '8000',
      },
      '.venv/bin/python',
      ['manage.py', 'runserver', '8000'],
    );
  });

  test('Go: package and program arguments', () {
    roundTrip(
      'go',
      {'package': './cmd/server', 'arguments': '-v'},
      'go',
      ['run', './cmd/server', '-v'],
    );
  });

  test('Rust: binary, release and program arguments after --', () {
    roundTrip(
      'rust',
      {'binary': 'api', 'release': 'true', 'arguments': '--verbose'},
      'cargo',
      ['run', '--bin', 'api', '--release', '--', '--verbose'],
    );
    roundTrip(
      'rust',
      {'binary': '', 'release': 'false', 'arguments': ''},
      'cargo',
      ['run'],
    );
  });

  test('Java / Kotlin: the wrapper script and its tasks', () {
    roundTrip(
      'jvm',
      {'tool': './gradlew', 'tasks': 'bootRun "--args=--debug --trace"'},
      './gradlew',
      ['bootRun', '--args=--debug --trace'],
    );
    roundTrip(
      'jvm',
      {'tool': 'mvn', 'tasks': 'spring-boot:run'},
      'mvn',
      ['spring-boot:run'],
    );
  });

  test('older runner types are unchanged', () {
    expect(RunnerPresets.handles('custom'), isFalse);
    expect(RunnerPresets.handles('web'), isFalse);
    expect(RunnerPresets.handles('flutter'), isFalse);
  });
}
