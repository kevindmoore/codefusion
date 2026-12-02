import 'dart:io';

import 'package:codefusion_host/src/git_engine.dart';

Future<void> main() async {
  final tempDir = await Directory.systemTemp.createTemp('codefusion_bench_');
  try {
    Future<void> git(List<String> args) async {
      final res = await Process.run(
        'git',
        args,
        workingDirectory: tempDir.path,
      );
      if (res.exitCode != 0) {
        throw StateError('git $args failed: ${res.stderr}');
      }
    }

    await git(['init', '-b', 'main']);
    await git(['config', 'user.email', 'bench@codefusion.dev']);
    await git(['config', 'user.name', 'CodeFusion Bench']);

    // Create 50 source files
    for (var i = 0; i < 50; i++) {
      await File('${tempDir.path}/file_$i.dart').writeAsString(
        List.generate(40, (l) => 'final line_${i}_$l = $l;').join('\n'),
      );
    }
    await git(['add', '.']);
    await git(['commit', '-m', 'Baseline 50 files']);

    final engine = GitEngine();
    final baseline = await engine.captureBaseline(
      assignmentId: 'bench-1',
      repositoryDir: tempDir.path,
      executionDir: tempDir.path,
    );

    // Modify 25 files
    for (var i = 0; i < 25; i++) {
      await File('${tempDir.path}/file_$i.dart').writeAsString(
        List.generate(
          40,
          (l) => l == 15
              ? 'final modified_$i = true;'
              : 'final line_${i}_$l = $l;',
        ).join('\n'),
      );
    }

    final swList = Stopwatch()..start();
    final changed = await engine.getChangedFiles(
      tempDir.path,
      baseline.baseSha,
    );
    swList.stop();

    final swDiff = Stopwatch()..start();
    final hunks = await engine.getFileDiff(
      tempDir.path,
      baseline.baseSha,
      'file_0.dart',
    );
    swDiff.stop();

    stdout.writeln(
      'Benchmark: changedFiles=${changed.length} in ${swList.elapsedMilliseconds}ms '
      '(target <500ms); singleFileDiffHunks=${hunks.length} in ${swDiff.elapsedMilliseconds}ms '
      '(target <1000ms)',
    );
  } finally {
    await tempDir.delete(recursive: true);
  }
}
