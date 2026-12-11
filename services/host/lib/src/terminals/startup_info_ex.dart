import 'dart:ffi';

/// `STARTUPINFOW` followed by the attribute list (`STARTUPINFOEXW`).
final class StartupInfoEx extends Struct {
  @Uint32()
  external int cb;
  external Pointer<Uint16> reserved;
  external Pointer<Uint16> desktop;
  external Pointer<Uint16> title;
  @Uint32()
  external int x;
  @Uint32()
  external int y;
  @Uint32()
  external int xSize;
  @Uint32()
  external int ySize;
  @Uint32()
  external int xCountChars;
  @Uint32()
  external int yCountChars;
  @Uint32()
  external int fillAttribute;
  @Uint32()
  external int flags;
  @Uint16()
  external int showWindow;
  @Uint16()
  external int reserved2Size;
  external Pointer<Uint8> reserved2;
  external Pointer stdInput;
  external Pointer stdOutput;
  external Pointer stdError;
  external Pointer attributeList;
}
