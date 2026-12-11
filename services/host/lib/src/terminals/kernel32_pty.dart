import 'dart:ffi';

import 'package:codefusion_host/src/terminals/process_information.dart';
import 'package:codefusion_host/src/terminals/startup_info_ex.dart';

/// The `kernel32.dll` calls a Windows pseudo console (ConPTY) needs, bound
/// with `dart:ffi`. Only the Windows terminal uses them; each isolate that
/// calls them binds its own copy.
class Kernel32Pty {
  const Kernel32Pty._();

  static final _k = DynamicLibrary.open('kernel32.dll');

  static const extendedStartupInfoPresent = 0x00080000;
  static const createUnicodeEnvironment = 0x00000400;
  static const procThreadAttributePseudoConsole = 0x00020016;
  static const startfUseStdHandles = 0x00000100;
  static const infinite = 0xFFFFFFFF;

  /// A console size as `COORD`, which is passed in a register by value.
  static int coord(int cols, int rows) =>
      (cols & 0xFFFF) | ((rows & 0xFFFF) << 16);

  static final createPipe = _k
      .lookupFunction<
        Int32 Function(Pointer<Pointer>, Pointer<Pointer>, Pointer, Uint32),
        int Function(Pointer<Pointer>, Pointer<Pointer>, Pointer, int)
      >('CreatePipe');

  static final createPseudoConsole = _k
      .lookupFunction<
        Int32 Function(Uint32, Pointer, Pointer, Uint32, Pointer<IntPtr>),
        int Function(int, Pointer, Pointer, int, Pointer<IntPtr>)
      >('CreatePseudoConsole');

  static final resizePseudoConsole = _k
      .lookupFunction<Int32 Function(IntPtr, Uint32), int Function(int, int)>(
        'ResizePseudoConsole',
      );

  static final closePseudoConsole = _k
      .lookupFunction<Void Function(IntPtr), void Function(int)>(
        'ClosePseudoConsole',
      );

  static final initializeProcThreadAttributeList = _k
      .lookupFunction<
        Int32 Function(Pointer, Uint32, Uint32, Pointer<IntPtr>),
        int Function(Pointer, int, int, Pointer<IntPtr>)
      >('InitializeProcThreadAttributeList');

  static final updateProcThreadAttribute = _k
      .lookupFunction<
        Int32 Function(
          Pointer,
          Uint32,
          IntPtr,
          Pointer,
          IntPtr,
          Pointer,
          Pointer,
        ),
        int Function(Pointer, int, int, Pointer, int, Pointer, Pointer)
      >('UpdateProcThreadAttribute');

  static final deleteProcThreadAttributeList = _k
      .lookupFunction<Void Function(Pointer), void Function(Pointer)>(
        'DeleteProcThreadAttributeList',
      );

  static final createProcess = _k
      .lookupFunction<
        Int32 Function(
          Pointer<Uint16>,
          Pointer<Uint16>,
          Pointer,
          Pointer,
          Int32,
          Uint32,
          Pointer,
          Pointer<Uint16>,
          Pointer<StartupInfoEx>,
          Pointer<ProcessInformation>,
        ),
        int Function(
          Pointer<Uint16>,
          Pointer<Uint16>,
          Pointer,
          Pointer,
          int,
          int,
          Pointer,
          Pointer<Uint16>,
          Pointer<StartupInfoEx>,
          Pointer<ProcessInformation>,
        )
      >('CreateProcessW');

  static final readFile = _k
      .lookupFunction<
        Int32 Function(
          Pointer,
          Pointer<Uint8>,
          Uint32,
          Pointer<Uint32>,
          Pointer,
        ),
        int Function(Pointer, Pointer<Uint8>, int, Pointer<Uint32>, Pointer)
      >('ReadFile');

  static final writeFile = _k
      .lookupFunction<
        Int32 Function(
          Pointer,
          Pointer<Uint8>,
          Uint32,
          Pointer<Uint32>,
          Pointer,
        ),
        int Function(Pointer, Pointer<Uint8>, int, Pointer<Uint32>, Pointer)
      >('WriteFile');

  static final waitForSingleObject = _k
      .lookupFunction<
        Uint32 Function(Pointer, Uint32),
        int Function(Pointer, int)
      >('WaitForSingleObject');

  static final getExitCodeProcess = _k
      .lookupFunction<
        Int32 Function(Pointer, Pointer<Uint32>),
        int Function(Pointer, Pointer<Uint32>)
      >('GetExitCodeProcess');

  static final closeHandle = _k
      .lookupFunction<Int32 Function(Pointer), int Function(Pointer)>(
        'CloseHandle',
      );

  /// `SetConsoleCtrlHandler(NULL, FALSE)` clears this process's "ignore
  /// Ctrl-C" mark, which every process it starts would inherit.
  static final setConsoleCtrlHandler = _k
      .lookupFunction<
        Int32 Function(Pointer, Int32),
        int Function(Pointer, int)
      >('SetConsoleCtrlHandler');

  static final getLastError = _k
      .lookupFunction<Uint32 Function(), int Function()>('GetLastError');
}
