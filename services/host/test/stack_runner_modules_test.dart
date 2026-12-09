import 'package:codefusion_host/src/module_registry.dart';
import 'package:codefusion_host/src/process_engine.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  test('web and backend runners are offered next to Flutter', () {
    final ids = ModuleRegistry().listModules().map((m) => m.id);
    expect(
      ids,
      containsAll([
        'flutter',
        'custom',
        'web',
        'node',
        'docker-compose',
        'python',
        'go',
        'rust',
        'jvm',
      ]),
    );
  });

  test('every field a preset reads is on its form, with a valid default', () {
    for (final module in ModuleRegistry().listModules()) {
      if (!RunnerPresets.handles(module.id)) continue;
      final defaults = {
        for (final f in module.fields) f.key: f.defaultValue ?? '',
      };
      // Building from the form's defaults gives a runnable command.
      final r = RunnerConfigBuilder.build(
        id: 'r',
        projectId: 'p',
        moduleId: module.id,
        name: module.name,
        values: defaults,
        projectRoot: '/src/app',
      );
      expect(r.executable, isNotEmpty, reason: module.id);
      // Reading it back only yields keys the form has.
      final back = RunnerConfigBuilder.valuesOf(r).keys.toSet()
        ..removeAll({'workingDirectory', 'environment', 'port'});
      expect(
        defaults.keys,
        containsAll(back),
        reason: '${module.id} reads keys its form lacks',
      );
      // A select's default is one of its options.
      for (final f in module.fields) {
        if (f.type == ModuleFieldType.select) {
          expect(f.options, contains(f.defaultValue), reason: f.key);
        }
      }
    }
  });

  test('Docker Compose and JVM runners get time to shut down', () {
    expect(
      ManagedProcessHandle.stopGrace('docker-compose'),
      greaterThanOrEqualTo(const Duration(seconds: 20)),
    );
    expect(
      ManagedProcessHandle.stopGrace('jvm'),
      greaterThan(ManagedProcessHandle.stopGrace('custom')),
    );
  });
}
