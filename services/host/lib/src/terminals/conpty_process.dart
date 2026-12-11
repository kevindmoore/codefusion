import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:codefusion_host/src/terminals/kernel32_pty.dart';
import 'package:codefusion_host/src/terminals/process_information.dart';
import 'package:codefusion_host/src/terminals/startup_info_ex.dart';
import 'package:core/io.dart';
import 'package:ffi/ffi.dart';

/// A program running in a Windows pseudo console (ConPTY), the system's own
/// terminal emulation (Windows 10 1809+): what Windows Terminal and VS Code
/// use. Its screen output, escape codes included, arrives on [stdout] as
/// UTF-8; keystrokes go to [stdin]. Windows' counterpart of the `script`
/// tool the Terminal panel uses on macOS and Linux.
///
/// Reading and waiting block, so each runs in its own isolate.
class ConPtyProcess implements Process {
  ConPtyProcess._(this.pid, this._console, this._input, this._process) {
    stdin = IOSink(_Input(this));
  }

  @override
  final int pid;

  /// The pseudo console (`HPCON`); closed by the waiting isolate.
  final int _console;
  final Pointer _input;
  final Pointer _process;
  final _stdout = StreamController<List<int>>();
  final _exit = Completer<int>();
  bool _exited = false;

  @override
  late final IOSink stdin;

  @override
  Stream<List<int>> get stdout => _stdout.stream;

  /// Always empty: a console has one output, [stdout].
  @override
  Stream<List<int>> get stderr => const Stream.empty();

  @override
  Future<int> get exitCode => _exit.future;

  /// Starts [executable] with [arguments] in a new [cols] × [rows] pseudo
  /// console, with [environment] as its whole environment (this process's
  /// when `null`). Throws [ProcessException] when Windows refuses.
  static Future<ConPtyProcess> start(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
    int cols = 80,
    int rows = 24,
  }) async {
    final k = Kernel32Pty.coord;
    return using((arena) async {
      final handles = arena<Pointer>(4);
      // The console reads keystrokes from inRead and writes the screen to
      // outWrite; this process holds the other two ends.
      if (Kernel32Pty.createPipe(handles, handles + 1, nullptr, 0) == 0 ||
          Kernel32Pty.createPipe(handles + 2, handles + 3, nullptr, 0) == 0) {
        throw ProcessException(executable, arguments, 'CreatePipe failed');
      }
      final (inRead, inWrite) = (handles[0], handles[1]);
      final (outRead, outWrite) = (handles[2], handles[3]);
      final console = arena<IntPtr>();
      final hr = Kernel32Pty.createPseudoConsole(
        k(cols, rows),
        inRead,
        outWrite,
        0,
        console,
      );
      // The console has its own copies of its ends.
      Kernel32Pty.closeHandle(inRead);
      Kernel32Pty.closeHandle(outWrite);
      if (hr != 0) {
        Kernel32Pty.closeHandle(inWrite);
        Kernel32Pty.closeHandle(outRead);
        throw ProcessException(
          executable,
          arguments,
          'CreatePseudoConsole failed (0x${hr.toUnsigned(32).toRadixString(16)}); '
          'needs Windows 10 version 1809 or later',
        );
      }
      try {
        final info = _startIn(
          console.value,
          executable,
          arguments,
          workingDirectory,
          environment,
          arena,
        );
        Kernel32Pty.closeHandle(info.thread);
        final process = ConPtyProcess._(
          info.processId,
          console.value,
          inWrite,
          info.process,
        );
        await process._listen(outRead);
        return process;
      } catch (_) {
        Kernel32Pty.closePseudoConsole(console.value);
        Kernel32Pty.closeHandle(inWrite);
        Kernel32Pty.closeHandle(outRead);
        rethrow;
      }
    });
  }

  static ProcessInformation _startIn(
    int console,
    String executable,
    List<String> arguments,
    String? workingDirectory,
    Map<String, String>? environment,
    Arena arena,
  ) {
    final size = arena<IntPtr>();
    // Asks for the list's size first; that call "fails" by design.
    Kernel32Pty.initializeProcThreadAttributeList(nullptr, 1, 0, size);
    final list = arena<Uint8>(size.value);
    if (Kernel32Pty.initializeProcThreadAttributeList(list, 1, 0, size) == 0) {
      throw ProcessException(executable, arguments, 'Attribute list failed');
    }
    try {
      if (Kernel32Pty.updateProcThreadAttribute(
            list,
            0,
            Kernel32Pty.procThreadAttributePseudoConsole,
            Pointer.fromAddress(console),
            sizeOf<IntPtr>(),
            nullptr,
            nullptr,
          ) ==
          0) {
        throw ProcessException(executable, arguments, 'Attach failed');
      }
      final startup = arena<StartupInfoEx>();
      startup.ref
        ..cb = sizeOf<StartupInfoEx>()
        // Null standard handles: without this a Host whose own output is
        // redirected (started hidden) would hand that to the shell instead
        // of the console.
        ..flags = Kernel32Pty.startfUseStdHandles
        ..attributeList = list;
      final info = arena<ProcessInformation>();
      // A Host started hidden, or by a tool that ignores Ctrl-C, passes
      // "ignore Ctrl-C" on to every child, and Ctrl-C in the terminal would
      // then do nothing. Clearing it only changes what children inherit.
      Kernel32Pty.setConsoleCtrlHandler(nullptr, 0);
      final commandLine = [
        executable,
        ...arguments,
      ].map(quote).join(' ').toNativeUtf16(allocator: arena);
      final dir = workingDirectory?.toNativeUtf16(allocator: arena);
      // `NAME=value` entries, each ending in a NUL, then one more NUL.
      final block = environment == null
          ? null
          : [for (final e in environment.entries) '${e.key}=${e.value}\u0000']
                .join()
                .toNativeUtf16(allocator: arena);
      final ok = Kernel32Pty.createProcess(
        nullptr,
        commandLine.cast(),
        nullptr,
        nullptr,
        0,
        Kernel32Pty.extendedStartupInfoPresent |
            (block == null ? 0 : Kernel32Pty.createUnicodeEnvironment),
        block ?? nullptr,
        dir?.cast() ?? nullptr,
        startup,
        info,
      );
      if (ok == 0) {
        throw ProcessException(
          executable,
          arguments,
          'CreateProcess failed',
          Kernel32Pty.getLastError(),
        );
      }
      return info.ref;
    } finally {
      Kernel32Pty.deleteProcThreadAttributeList(list);
    }
  }

  Future<void> _listen(Pointer outRead) async {
    final output = ReceivePort();
    output.listen((message) {
      if (message is TransferableTypedData) {
        _stdout.add(message.materialize().asUint8List());
      } else {
        output.close();
        Kernel32Pty.closeHandle(outRead);
        unawaited(_stdout.close());
      }
    });
    final exited = ReceivePort();
    exited.listen((code) {
      exited.close();
      _exited = true;
      Kernel32Pty.closeHandle(_input);
      Kernel32Pty.closeHandle(_process);
      _exit.complete(code as int);
    });
    await Isolate.spawn(_read, (outRead.address, output.sendPort));
    await Isolate.spawn(_wait, (_process.address, _console, exited.sendPort));
  }

  /// Copies the console's output to [ConPtyProcess.stdout] until it closes.
  static void _read((int, SendPort) args) {
    final (handle, port) = args;
    const chunk = 16 * 1024;
    final buffer = malloc<Uint8>(chunk);
    final count = malloc<Uint32>();
    try {
      while (Kernel32Pty.readFile(
                Pointer.fromAddress(handle),
                buffer,
                chunk,
                count,
                nullptr,
              ) !=
              0 &&
          count.value > 0) {
        port.send(
          TransferableTypedData.fromList([
            Uint8List.fromList(buffer.asTypedList(count.value)),
          ]),
        );
      }
    } finally {
      malloc
        ..free(buffer)
        ..free(count);
      port.send(null);
    }
  }

  /// Waits for the program to end, then closes its console, which ends
  /// [_read] and anything else still attached to it.
  static void _wait((int, int, SendPort) args) {
    final (handle, console, port) = args;
    final process = Pointer.fromAddress(handle);
    Kernel32Pty.waitForSingleObject(process, Kernel32Pty.infinite);
    final code = malloc<Uint32>();
    final ok = Kernel32Pty.getExitCodeProcess(process, code) != 0;
    final exitCode = ok ? code.value.toSigned(32) : -1;
    malloc.free(code);
    Kernel32Pty.closePseudoConsole(console);
    port.send(exitCode);
  }

  /// Changes the console's size; full-screen programs redraw to fit.
  void resize(int cols, int rows) {
    if (_exited || cols < 1 || rows < 1) return;
    Kernel32Pty.resizePseudoConsole(_console, Kernel32Pty.coord(cols, rows));
  }

  void _write(List<int> data) {
    if (_exited || data.isEmpty) return;
    final buffer = malloc<Uint8>(data.length);
    final written = malloc<Uint32>();
    try {
      buffer.asTypedList(data.length).setAll(0, data);
      Kernel32Pty.writeFile(_input, buffer, data.length, written, nullptr);
    } finally {
      malloc
        ..free(buffer)
        ..free(written);
    }
  }

  /// Ends the program and everything it started; [signal] is ignored
  /// (Windows has none).
  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    if (_exited) return false;
    return ProcessStopper.stopPid(pid, force: true);
  }

  /// [argument] quoted for a Windows command line, the way programs split
  /// it back (`CommandLineToArgvW` and the C runtime).
  static String quote(String argument) {
    if (argument.isNotEmpty && !argument.contains(RegExp(r'[\s"]'))) {
      return argument;
    }
    final out = StringBuffer('"');
    var slashes = 0;
    for (final c in argument.split('')) {
      if (c == r'\') {
        slashes++;
        continue;
      }
      out.write(r'\' * (c == '"' ? slashes * 2 + 1 : slashes));
      out.write(c);
      slashes = 0;
    }
    out
      ..write(r'\' * (slashes * 2))
      ..write('"');
    return out.toString();
  }
}

/// Feeds [IOSink] writes to the console.
class _Input implements StreamConsumer<List<int>> {
  _Input(this._process);

  final ConPtyProcess _process;

  @override
  Future<void> addStream(Stream<List<int>> stream) =>
      stream.forEach(_process._write);

  @override
  Future<void> close() async {}
}
