import 'dart:io';

import 'package:codefusion_host/src/routing/claude_cli_classifier.dart';

import 'fake_router_process.dart';

export 'fake_router_process.dart';

/// One `claude` start as the classifier asked for it.
typedef RouterSpawn = ({
  String executable,
  List<String> args,
  String? workingDirectory,
  Map<String, String>? environment,
  bool includeParentEnvironment,
  bool runInShell,
});

/// A [RouterProcessStarter] that records each spawn and returns [next].
class FakeRouterStarter {
  FakeRouterStarter(this.next);

  FakeRouterProcess Function() next;
  final spawns = <RouterSpawn>[];

  Future<Process> call(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
    bool includeParentEnvironment = true,
    bool runInShell = false,
  }) async {
    spawns.add((
      executable: executable,
      args: arguments,
      workingDirectory: workingDirectory,
      environment: environment,
      includeParentEnvironment: includeParentEnvironment,
      runInShell: runInShell,
    ));
    return next();
  }
}
