import 'package:core/src/models/module_models.dart';
import 'package:core/src/models/runner.dart';
import 'package:core/src/runners/runner_args.dart';
import 'package:core/src/runners/runner_presets.dart';

/// Turns a module form's values into a [RunnerConfig] and back, so editing a
/// saved runner shows what the user typed.
abstract final class RunnerConfigBuilder {
  /// Placeholder in a web runner's arguments for the Port field.
  static const portToken = '{port}';

  /// Flutter's flag for a `.json` or `.env` file of defines; it may repeat.
  static const _defineFileFlag = '--dart-define-from-file=';

  /// Required fields of [module] left empty in [values].
  static List<ModuleFieldSchema> missingRequired(
    DevelopmentModuleDefinition module,
    Map<String, String> values,
  ) => [
    for (final f in module.fields)
      if (f.required && (values[f.key] ?? '').trim().isEmpty) f,
  ];

  static RunnerConfig build({
    required String id,
    required String projectId,
    required String moduleId,
    required String name,
    required Map<String, String> values,
    String? projectRoot,
  }) {
    String value(String key, [String fallback = '']) {
      final v = (values[key] ?? '').trim();
      return v.isEmpty ? fallback : v;
    }

    final environment = parseEnvironment(value('environment'));
    if (moduleId == 'flutter') {
      final flavor = value('flavor');
      return RunnerConfig(
        id: id,
        projectId: projectId,
        name: name,
        executable: 'flutter',
        arguments: [
          'run',
          '--machine',
          '-d',
          value('targetDevice', 'macos'),
          '--${value('mode', 'debug')}',
          '-t',
          value('entryPoint', 'lib/main.dart'),
          if (flavor.isNotEmpty) ...['--flavor', flavor],
          for (final d in RunnerArgs.split(value('dartDefines')))
            d.startsWith('--dart-define') ? d : '--dart-define=$d',
          for (final f in RunnerArgs.split(value('dartDefineFiles')))
            '$_defineFileFlag$f',
        ],
        workingDirectory: projectRoot,
        environment: environment,
        moduleId: 'flutter',
      );
    }
    var (executable, args) = RunnerPresets.handles(moduleId)
        ? RunnerPresets.build(moduleId, value)
        : (value('executable'), RunnerArgs.split(value('arguments')));
    final port = value('port');
    if (RunnerPresets.portModules.contains(moduleId) && port.isNotEmpty) {
      args = [for (final a in args) a.replaceAll(portToken, port)];
      environment['PORT'] = port;
    }
    return RunnerConfig(
      id: id,
      projectId: projectId,
      name: name,
      executable: executable,
      arguments: args,
      workingDirectory: value('workingDirectory', projectRoot ?? ''),
      environment: environment,
      moduleId: moduleId,
    );
  }

  /// The form values that [build] would turn into [runner].
  static Map<String, String> valuesOf(RunnerConfig runner) {
    final env = {...runner.environment};
    if (runner.moduleId == 'flutter') {
      final args = runner.arguments;
      String after(String flag, String fallback) {
        final i = args.indexOf(flag);
        return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
      }

      return {
        'targetDevice': after('-d', 'macos'),
        'entryPoint': after('-t', 'lib/main.dart'),
        'mode': args.contains('--profile')
            ? 'profile'
            : (args.contains('--release') ? 'release' : 'debug'),
        'flavor': after('--flavor', ''),
        'dartDefines': RunnerArgs.join([
          for (final a in args)
            if (a.startsWith('--dart-define=')) a.substring(14),
        ]),
        'dartDefineFiles': RunnerArgs.join([
          for (final a in args)
            if (a.startsWith(_defineFileFlag))
              a.substring(_defineFileFlag.length),
        ]),
        'environment': formatEnvironment(env),
      };
    }
    var args = runner.arguments;
    final port = RunnerPresets.portModules.contains(runner.moduleId)
        ? env.remove('PORT')
        : null;
    if (port != null) {
      args = [
        for (final a in args)
          a == port
              ? portToken
              : a.endsWith('=$port')
              ? '${a.substring(0, a.length - port.length)}$portToken'
              : a,
      ];
    }
    return {
      if (RunnerPresets.handles(runner.moduleId))
        ...RunnerPresets.read(runner.moduleId, runner.executable, args)
      else ...{
        'executable': runner.executable,
        'arguments': RunnerArgs.join(args),
      },
      'workingDirectory': ?runner.workingDirectory,
      'port': ?port,
      'environment': formatEnvironment(env),
    };
  }

  /// `KEY=value` pairs separated by spaces; quote a value with spaces.
  static Map<String, String> parseEnvironment(String text) => {
    for (final pair in RunnerArgs.split(text))
      if (pair.indexOf('=') case final i when i > 0)
        pair.substring(0, i): pair.substring(i + 1),
  };

  static String formatEnvironment(Map<String, String> env) =>
      RunnerArgs.join([for (final e in env.entries) '${e.key}=${e.value}']);
}
