/// What the desktop app knows about the local CodeFusion Host it can start.
enum HostLaunchState {
  /// No bundled Host (mobile, tests, or a dev run without one), or the app
  /// is set to a Host on another machine: the app behaves as before.
  unavailable,

  /// Not checked yet.
  unknown,

  /// Asking `/health` whether a Host answers.
  checking,

  /// Started the bundled Host and waiting for `/health`.
  starting,

  /// A Host answers `/health` (the bundled one or one started another way).
  running,

  /// Nothing answers `/health`.
  stopped,

  /// Starting the Host failed or it didn't answer in time.
  failed,
}
