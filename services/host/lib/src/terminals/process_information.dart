import 'dart:ffi';

/// `PROCESS_INFORMATION`.
final class ProcessInformation extends Struct {
  external Pointer process;
  external Pointer thread;
  @Uint32()
  external int processId;
  @Uint32()
  external int threadId;
}
