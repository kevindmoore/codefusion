import 'dart:io';

import 'package:core/src/io/platform_env.dart';
import 'package:core/src/io/process_stopper.dart';

/// Runs a program and returns its result; replaceable in tests.
typedef CommandRunner = Future<ProcessResult> Function(
  String executable,
  List<String> arguments,
);

/// The operating-system commands CodeFusion needs, behind one interface:
/// opening a link, finding which process listens on a port, asking what a
/// process is, stopping it, and starting a program in the background.
///
/// [PosixCommands] uses the macOS/Linux tools (`open`, `lsof`, `ps`, `sh`),
/// [WindowsCommands] the Windows ones (`rundll32`, `netstat`, `tasklist`,
/// `taskkill`). Code calls [PlatformCommands.current] and never names a
/// platform's tool itself.
abstract class PlatformCommands {
  PlatformCommands(this.env, CommandRunner? run) : _run = run ?? _runProcess;

  /// The commands for [env]'s platform ([PlatformEnv.current] by default).
  /// [isMacOS] only matters off Windows; it defaults to this machine.
  factory PlatformCommands.forPlatform({
    PlatformEnv? env,
    CommandRunner? run,
    bool? isMacOS,
  }) {
    final e = env ?? PlatformEnv.current;
    return e.isWindows
        ? WindowsCommands(env: e, run: run)
        : PosixCommands(env: e, run: run, isMacOS: isMacOS);
  }

  /// This machine's commands.
  static final PlatformCommands current = PlatformCommands.forPlatform();

  final PlatformEnv env;
  final CommandRunner _run;

  /// Opens [url] in the default browser. Only `http` and `https` links are
  /// opened, so a link from elsewhere can't start another kind of handler.
  /// Returns whether the request was handed to the system.
  Future<bool> openUrl(Uri url) async {
    if (url.scheme != 'http' && url.scheme != 'https') return false;
    return _opens(await _tryRun(openUrlCommand(url)));
  }

  /// Shows [path] (a file or a folder) in Finder / File Explorer.
  Future<bool> reveal(String path) async =>
      _opens(await _tryRun(revealCommand(path)));

  /// The command [openUrl] runs.
  (String, List<String>) openUrlCommand(Uri url);

  /// The command [reveal] runs.
  (String, List<String>) revealCommand(String path);

  /// Whether an open command's result means it worked.
  bool _opens(ProcessResult? result) => result != null && result.exitCode == 0;

  /// The pids listening for TCP connections on [port]; empty when none, or
  /// when they can't be listed.
  Future<List<int>> listeningPids(int port);

  /// What [pid] runs (a path or a program file name), or `null` when no
  /// such process exists.
  Future<String?> processName(int pid);

  /// Whether [command] (from [processName]) is the program at [executable].
  /// Compares file names, without `.exe` and, on Windows, ignoring case.
  bool isProgram(String command, String executable) {
    String name(String s) {
      var n = env.paths.basename(s.trim());
      if (env.isWindows) {
        n = n.toLowerCase();
        if (n.endsWith('.exe')) n = n.substring(0, n.length - 4);
      }
      return n;
    }

    return name(command) == name(executable);
  }

  /// Asks [pid] to stop; [force] ends it at once. On Windows its child
  /// processes stop with it. Returns whether the request was sent.
  bool stop(int pid, {bool force = false}) {
    try {
      return ProcessStopper.stopPid(pid, force: force);
    } catch (_) {
      return false;
    }
  }

  /// How to start [executable] in the background with its output added to
  /// [logPath]. Starting it is up to the caller.
  (String, List<String>) backgroundCommand(
    String executable,
    List<String> arguments,
    String logPath,
  );

  /// The shell a terminal opens.
  String get defaultShell;

  /// Where installed applications live, for a file picker.
  String get applicationsFolder;

  /// File extensions an application picker accepts.
  List<String> get applicationExtensions;

  /// The arguments that open [file] with the application at [app].
  (String, List<String>) openWithCommand(String app, String file);

  Future<ProcessResult?> _tryRun((String, List<String>) command) async {
    try {
      return await _run(command.$1, command.$2);
    } catch (_) {
      return null;
    }
  }

  static Future<ProcessResult> _runProcess(String exe, List<String> args) =>
      Process.run(exe, args, runInShell: false);
}

/// macOS and Linux.
class PosixCommands extends PlatformCommands {
  PosixCommands({PlatformEnv? env, CommandRunner? run, bool? isMacOS})
    : isMacOS = isMacOS ?? Platform.isMacOS,
      super(env ?? PlatformEnv.current, run);

  final bool isMacOS;

  @override
  (String, List<String>) openUrlCommand(Uri url) =>
      isMacOS ? ('/usr/bin/open', ['$url']) : ('xdg-open', ['$url']);

  @override
  (String, List<String>) revealCommand(String path) => isMacOS
      ? ('/usr/bin/open', ['-R', path])
      : ('xdg-open', [env.paths.dirname(path)]);

  @override
  Future<List<int>> listeningPids(int port) async {
    final result = await _tryRun((
      isMacOS ? '/usr/sbin/lsof' : 'lsof',
      ['-nP', '-t', '-iTCP:$port', '-sTCP:LISTEN'],
    ));
    if (result == null) return const [];
    return [
      for (final line in '${result.stdout}'.split('\n'))
        ?int.tryParse(line.trim()),
    ];
  }

  @override
  Future<String?> processName(int pid) async {
    final result = await _tryRun((
      '/bin/ps',
      ['-p', '$pid', '-o', 'stat=', '-o', 'comm='],
    ));
    if (result == null || result.exitCode != 0) return null;
    return parsePsStatComm('${result.stdout}');
  }

  /// The command from `ps -o stat= -o comm=` output (`S  /bin/thing`), or
  /// `null` for no process or a zombie (`Z  <defunct>`): one that exited
  /// but whose parent hasn't collected it. Counting a zombie as running
  /// kept CodeFusion Control saying "Starting…" for days.
  static String? parsePsStatComm(String output) {
    final line = output.trim();
    if (line.isEmpty) return null;
    final match = RegExp(r'^(\S+)\s+(.+)$').firstMatch(line);
    if (match == null) return null;
    if (match.group(1)!.startsWith('Z')) return null;
    final command = match.group(2)!.trim();
    return command.isEmpty ? null : command;
  }

  /// A fixed shell script (no user input) adds the output to the log, then
  /// becomes the program (`exec`), so the started pid is the program's.
  @override
  (String, List<String>) backgroundCommand(
    String executable,
    List<String> arguments,
    String logPath,
  ) => (
    '/bin/sh',
    [
      '-c',
      r'log="$1"; shift; exec "$@" >>"$log" 2>&1',
      'sh',
      logPath,
      executable,
      ...arguments,
    ],
  );

  @override
  String get defaultShell {
    final fromEnv = env.env['SHELL'];
    if (fromEnv != null && fromEnv.isNotEmpty) return fromEnv;
    return isMacOS ? '/bin/zsh' : '/bin/bash';
  }

  @override
  String get applicationsFolder => isMacOS ? '/Applications' : '/usr/bin';

  @override
  List<String> get applicationExtensions => isMacOS ? const ['app'] : const [];

  @override
  (String, List<String>) openWithCommand(String app, String file) =>
      isMacOS ? ('/usr/bin/open', ['-a', app, file]) : (app, [file]);
}

/// Windows.
class WindowsCommands extends PlatformCommands {
  WindowsCommands({PlatformEnv? env, CommandRunner? run})
    : super(env ?? PlatformEnv.current, run);

  String get _system32 =>
      env.paths.join(env.env['SystemRoot'] ?? r'C:\Windows', 'System32');

  /// `rundll32 url.dll,FileProtocolHandler` hands the link to the default
  /// browser without `cmd.exe`, which would read `&` in a query string as
  /// a second command.
  @override
  (String, List<String>) openUrlCommand(Uri url) => (
    env.paths.join(_system32, 'rundll32.exe'),
    ['url.dll,FileProtocolHandler', '$url'],
  );

  @override
  (String, List<String>) revealCommand(String path) => (
    env.paths.join(env.env['SystemRoot'] ?? r'C:\Windows', 'explorer.exe'),
    ['/select,$path'],
  );

  /// Explorer's exit code is 1 even when it opened the window.
  @override
  bool _opens(ProcessResult? result) =>
      result != null &&
      (result.exitCode == 0 ||
          (result.exitCode == 1 && '${result.stderr}'.trim().isEmpty));

  /// Parses `netstat -ano -p TCP` (and `TCPv6`). A listening socket's
  /// remote address is `0.0.0.0:0` or `[::]:0`; that is used instead of
  /// the state column, which Windows translates ("ABHÖREN").
  @override
  Future<List<int>> listeningPids(int port) async {
    final pids = <int>{};
    for (final proto in const ['TCP', 'TCPv6']) {
      final result = await _tryRun((
        env.paths.join(_system32, 'netstat.exe'),
        ['-ano', '-p', proto],
      ));
      if (result == null || result.exitCode != 0) continue;
      pids.addAll(parseNetstat('${result.stdout}', port));
    }
    return pids.toList();
  }

  /// The pids `netstat -ano` [output] shows listening on [port].
  static List<int> parseNetstat(String output, int port) => [
    for (final line in output.split('\n'))
      if (line.trim().split(RegExp(r'\s+'))
          case [final proto, final local, final remote, ..., final pid]
          when proto.toUpperCase().startsWith('TCP') &&
              local.endsWith(':$port') &&
              (remote == '0.0.0.0:0' || remote == '[::]:0'))
        ?int.tryParse(pid),
  ];

  @override
  Future<String?> processName(int pid) async {
    final result = await _tryRun((
      env.paths.join(_system32, 'tasklist.exe'),
      ['/FI', 'PID eq $pid', '/FO', 'CSV', '/NH'],
    ));
    if (result == null || result.exitCode != 0) return null;
    return parseTasklist('${result.stdout}', pid);
  }

  /// The image name for [pid] in `tasklist /FO CSV /NH` [output]
  /// (`"codefusion_host.exe","1234",...`), or `null` when it isn't listed
  /// (tasklist then prints a translated "INFO: ..." line instead).
  static String? parseTasklist(String output, int pid) {
    for (final line in output.split('\n')) {
      final fields = RegExp(r'"([^"]*)"')
          .allMatches(line)
          .map((m) => m.group(1)!)
          .toList();
      if (fields.length >= 2 && fields[1] == '$pid') return fields[0];
    }
    return null;
  }

  /// The `PATH` a program started now would get: the system `Path` and then
  /// the user's, read from the registry. A running program keeps the `PATH`
  /// it inherited when it started, so it misses tools installed since then,
  /// or since its parent (a terminal, an editor) started. `null` when
  /// neither can be read.
  Future<String?> registryPath() async {
    final reg = env.paths.join(_system32, 'reg.exe');
    final parts = <String>[];
    for (final key in const [
      r'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment',
      r'HKCU\Environment',
    ]) {
      final result = await _tryRun((reg, ['query', key, '/v', 'Path']));
      if (result == null || result.exitCode != 0) continue;
      final value = parseRegQuery('${result.stdout}', 'Path');
      if (value != null && value.isNotEmpty) parts.add(expandVariables(value));
    }
    return parts.isEmpty ? null : parts.join(';');
  }

  /// The data of value [name] in `reg query` [output]
  /// (`    Path    REG_EXPAND_SZ    C:\a;%USERPROFILE%\b`).
  static String? parseRegQuery(String output, String name) {
    final pattern = RegExp(
      '^\\s+${RegExp.escape(name)}\\s+REG_(?:EXPAND_)?SZ\\s+(.*?)\\s*\$',
      caseSensitive: false,
    );
    for (final line in output.split('\n')) {
      final m = pattern.firstMatch(line.replaceAll('\r', ''));
      if (m != null) return m.group(1);
    }
    return null;
  }

  /// [value] with `%NAME%` replaced from [env] (names ignore case, as on
  /// Windows); unknown names are left as they are.
  String expandVariables(String value) {
    final upper = {
      for (final e in env.env.entries) e.key.toUpperCase(): e.value,
    };
    return value.replaceAllMapped(
      RegExp('%([^%;]+)%'),
      (m) => upper[m.group(1)!.toUpperCase()] ?? m.group(0)!,
    );
  }

  /// A detached program on Windows has no console to write to, and there is
  /// no `exec`: it starts directly. The Host writes its own log.
  @override
  (String, List<String>) backgroundCommand(
    String executable,
    List<String> arguments,
    String logPath,
  ) => (executable, arguments);

  /// PowerShell 7 when installed, else the Windows PowerShell every Windows
  /// has.
  @override
  String get defaultShell =>
      env.findExecutable('pwsh') ?? env.resolveExecutable('powershell');

  @override
  String get applicationsFolder =>
      env.env['ProgramFiles'] ?? r'C:\Program Files';

  @override
  List<String> get applicationExtensions => const ['exe', 'cmd', 'bat'];

  @override
  (String, List<String>) openWithCommand(String app, String file) =>
      (app, [file]);
}
