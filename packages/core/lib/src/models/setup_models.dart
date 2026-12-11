import 'package:freezed_annotation/freezed_annotation.dart';

part 'setup_models.freezed.dart';
part 'setup_models.g.dart';

/// What a setup row is for.
enum SetupItemKind {
  /// An AI coding tool CodeFusion drives (Claude Code, Codex, …).
  provider,

  /// A server that runs local models (LM Studio, Ollama, …).
  modelServer,

  /// A tool projects need that the user installs themselves (git, Flutter).
  tool,
}

enum SetupItemState {
  /// Found and answered.
  ready,

  /// Not found anywhere CodeFusion looked.
  missing,

  /// Found, but it failed when asked for its version or models.
  broken,
}

/// One row of the first-run setup screen.
@freezed
abstract class SetupItem with _$SetupItem {
  const factory SetupItem({
    required String id,
    required String name,
    required SetupItemKind kind,
    required SetupItemState state,

    /// Where the executable (or server) was found.
    String? location,
    String? version,

    /// Why the row isn't ready, or what was found (e.g. the server's models).
    String? detail,

    /// The vendor's install or download page.
    required String docsUrl,

    /// For a provider: the provider kind name it backs (`claudeCode`, …).
    String? provider,

    /// The command the Host would run to install it ([HostMethods.setupInstall]),
    /// shown to the user first; `null` when it can't install it here.
    String? installCommand,
  }) = _SetupItem;

  factory SetupItem.fromJson(Map<String, Object?> json) =>
      _$SetupItemFromJson(json);
}
