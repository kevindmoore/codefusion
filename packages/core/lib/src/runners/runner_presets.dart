import 'package:core/src/runners/runner_args.dart';

/// Reads one form value, with [fallback] when it is empty.
typedef RunnerFormValue = String Function(String key, [String fallback]);

/// Ready-made runners for common stacks beyond Flutter: the user fills in a
/// few fields (script, services, task) instead of a raw command line.
///
/// Each preset turns its form values into an executable and arguments, and
/// reads them back so editing a saved runner shows what was typed. The
/// working directory, port and environment are handled by
/// `RunnerConfigBuilder` for every module alike.
abstract final class RunnerPresets {
  static const node = 'node';
  static const dockerCompose = 'docker-compose';
  static const python = 'python';
  static const go = 'go';
  static const rust = 'rust';
  static const jvm = 'jvm';

  /// Modules with a Port field: `{port}` in their arguments is replaced by
  /// it, and it is set as `PORT` (which most dev servers read).
  static const portModules = {'web', node, python, go, rust};

  static bool handles(String moduleId) => _presets.containsKey(moduleId);

  static (String, List<String>) build(String moduleId, RunnerFormValue value) =>
      _presets[moduleId]!.build(value);

  static Map<String, String> read(
    String moduleId,
    String executable,
    List<String> args,
  ) => _presets[moduleId]!.read(executable, args);

  static final Map<String, _Preset> _presets = {
    node: _NodeScript(),
    dockerCompose: _DockerCompose(),
    python: _Python(),
    go: _GoRun(),
    rust: _CargoRun(),
    jvm: _JvmBuildTool(),
  };
}

abstract class _Preset {
  (String, List<String>) build(RunnerFormValue value);
  Map<String, String> read(String executable, List<String> args);
}

List<String> _split(String text) => RunnerArgs.split(text);
String _join(Iterable<String> args) => RunnerArgs.join(args.toList());

/// `npm run dev -- --host`, `pnpm run dev --host`, ...
class _NodeScript implements _Preset {
  @override
  (String, List<String>) build(RunnerFormValue value) {
    final manager = value('packageManager', 'npm');
    final extra = _split(value('arguments'));
    return (
      manager,
      [
        'run',
        value('script', 'dev'),
        // npm needs `--` to pass arguments on to the script.
        if (extra.isNotEmpty && manager == 'npm') '--',
        ...extra,
      ],
    );
  }

  @override
  Map<String, String> read(String executable, List<String> args) {
    var rest = args.length > 2 ? args.sublist(2) : const <String>[];
    if (executable == 'npm' && rest.isNotEmpty && rest.first == '--') {
      rest = rest.sublist(1);
    }
    return {
      'packageManager': executable,
      'script': args.length > 1 ? args[1] : '',
      'arguments': _join(rest),
    };
  }
}

/// `docker compose [-f file] up [--build] [services...]`
class _DockerCompose implements _Preset {
  @override
  (String, List<String>) build(RunnerFormValue value) {
    final file = value('composeFile');
    return (
      'docker',
      [
        'compose',
        if (file.isNotEmpty) ...['-f', file],
        'up',
        if (value('rebuild') == 'true') '--build',
        ..._split(value('services')),
      ],
    );
  }

  @override
  Map<String, String> read(String executable, List<String> args) {
    var i = 1; // after "compose"
    var file = '';
    if (i + 1 < args.length && args[i] == '-f') {
      file = args[i + 1];
      i += 2;
    }
    if (i < args.length && args[i] == 'up') i++;
    final rebuild = i < args.length && args[i] == '--build';
    if (rebuild) i++;
    return {
      'composeFile': file,
      'rebuild': '$rebuild',
      'services': _join(args.skip(i)),
    };
  }
}

/// `python3 manage.py runserver`, `.venv/bin/python -m uvicorn main:app`
class _Python implements _Preset {
  @override
  (String, List<String>) build(RunnerFormValue value) =>
      (value('interpreter', 'python3'), _split(value('arguments')));

  @override
  Map<String, String> read(String executable, List<String> args) => {
    'interpreter': executable,
    'arguments': _join(args),
  };
}

/// `go run ./cmd/server args...`
class _GoRun implements _Preset {
  @override
  (String, List<String>) build(RunnerFormValue value) =>
      ('go', ['run', value('package', '.'), ..._split(value('arguments'))]);

  @override
  Map<String, String> read(String executable, List<String> args) => {
    'package': args.length > 1 ? args[1] : '.',
    'arguments': _join(args.skip(2)),
  };
}

/// `cargo run [--bin name] [--release] [-- args...]`
class _CargoRun implements _Preset {
  @override
  (String, List<String>) build(RunnerFormValue value) {
    final bin = value('binary');
    final extra = _split(value('arguments'));
    return (
      'cargo',
      [
        'run',
        if (bin.isNotEmpty) ...['--bin', bin],
        if (value('release') == 'true') '--release',
        if (extra.isNotEmpty) ...['--', ...extra],
      ],
    );
  }

  @override
  Map<String, String> read(String executable, List<String> args) {
    var bin = '';
    var release = false;
    var extra = const <String>[];
    for (var i = 1; i < args.length; i++) {
      final a = args[i];
      if (a == '--') {
        extra = args.sublist(i + 1);
        break;
      }
      if (a == '--bin' && i + 1 < args.length) {
        bin = args[++i];
      } else if (a == '--release') {
        release = true;
      }
    }
    return {'binary': bin, 'release': '$release', 'arguments': _join(extra)};
  }
}

/// `./gradlew bootRun`, `mvn spring-boot:run`, ...
class _JvmBuildTool implements _Preset {
  @override
  (String, List<String>) build(RunnerFormValue value) =>
      (value('tool', './gradlew'), _split(value('tasks', 'bootRun')));

  @override
  Map<String, String> read(String executable, List<String> args) => {
    'tool': executable,
    'tasks': _join(args),
  };
}
