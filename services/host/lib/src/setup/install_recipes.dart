/// One way to install a setup tool: [runner] (found like any other tool:
/// `powershell`, `bash`, `npm`, `brew`) started with [args]. [command] is
/// what the user is shown before agreeing to it, and [signIn] what they do
/// afterwards.
typedef InstallRecipe = ({
  String runner,
  List<String> args,
  String command,
  String? signIn,
});

/// The vendor-documented installers for the tools the setup screen can
/// install itself. Each script installs for the current user only, so none
/// needs an administrator. Tools with no entry (Antigravity, Flutter, Git,
/// cloudflared) keep their install-page link.
///
/// The shell runs a fixed script (no user input): the vendor's own one-line
/// install command, the same text [InstallRecipe.command] shows.
class InstallRecipes {
  const InstallRecipes._();

  /// The ways to install [id] on this kind of computer, most preferred
  /// first; empty when the setup screen can't install it.
  static List<InstallRecipe> forTool(
    String id, {
    required bool isWindows,
    required bool isMacOS,
  }) => switch (id) {
    'claude' => [
      if (isWindows)
        _powershell('irm https://claude.ai/install.ps1 | iex', 'claude')
      else
        _bash('curl -fsSL https://claude.ai/install.sh | bash', 'claude'),
    ],
    'codex' => [
      if (isWindows)
        _powershell('irm https://chatgpt.com/codex/install.ps1 | iex', 'codex')
      else if (isMacOS)
        (
          runner: 'brew',
          args: const ['install', '--cask', 'codex'],
          command: 'brew install --cask codex',
          signIn: 'codex',
        ),
      _npm('@openai/codex', 'codex'),
    ],
    'opencode' => [
      if (!isWindows)
        _bash(
          'curl -fsSL https://opencode.ai/install | bash',
          'opencode auth login',
        ),
      _npm('opencode-ai', 'opencode auth login'),
      // A new PC has no Node.js, so no npm: install it first.
      if (isWindows) _npmAfterNode('opencode-ai', 'opencode auth login'),
    ],
    'antigravity' => [
      if (isWindows) _winget('Google.AntigravityCLI', signIn: 'agy'),
    ],
    'grok' => [
      if (isWindows)
        _powershell('irm https://x.ai/cli/install.ps1 | iex', 'grok login')
      else
        _bash('curl -fsSL https://x.ai/cli/install.sh | bash', 'grok login'),
    ],
    'git' => [if (isWindows) _winget('Git.Git')],
    'cloudflared' => [
      if (isWindows)
        _winget('Cloudflare.cloudflared')
      else if (isMacOS)
        (
          runner: 'brew',
          args: const ['install', 'cloudflared'],
          command: 'brew install cloudflared',
          signIn: null,
        ),
    ],
    _ => const [],
  };

  /// Windows' package manager (in every Windows 10 1809+ and 11). Without
  /// a prompt to answer: the agreements are accepted for the user, who
  /// pressed Install. An installer for all users still shows Windows'
  /// administrator prompt.
  static const _wingetFlags = [
    '--exact',
    '--accept-package-agreements',
    '--accept-source-agreements',
    '--disable-interactivity',
  ];

  static InstallRecipe _winget(String id, {String? signIn}) => (
    runner: 'winget',
    args: ['install', '--id', id, ..._wingetFlags],
    command: 'winget install --id $id',
    signIn: signIn,
  );

  /// Installs Node.js with winget when npm is missing, then [package] with
  /// npm. PowerShell keeps the PATH it started with, so it is read again
  /// from the registry after Node.js's installer changed it.
  static InstallRecipe _npmAfterNode(String package, String signIn) =>
      _powershell(
        'if (-not (Get-Command npm -ErrorAction SilentlyContinue)) { '
        'winget install --id OpenJS.NodeJS.LTS ${_wingetFlags.join(' ')}; '
        r"$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') "
        r"+ ';' + [Environment]::GetEnvironmentVariable('Path', 'User') }; "
        'npm install -g $package; exit \$LASTEXITCODE',
        signIn,
      );

  static InstallRecipe _powershell(String script, String signIn) => (
    runner: 'powershell',
    args: [
      '-NoProfile',
      '-NonInteractive',
      '-ExecutionPolicy',
      'Bypass',
      '-Command',
      script,
    ],
    command: script,
    signIn: signIn,
  );

  static InstallRecipe _bash(String script, String signIn) =>
      (runner: 'bash', args: ['-c', script], command: script, signIn: signIn);

  static InstallRecipe _npm(String package, String signIn) => (
    runner: 'npm',
    args: ['install', '-g', package],
    command: 'npm install -g $package',
    signIn: signIn,
  );
}
