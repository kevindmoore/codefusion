import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The app's keyboard shortcuts on every platform: Cmd (⌘) on macOS, Ctrl
/// on Windows and Linux. Each shortcut is written once with [primary], and
/// hints use [hint] / [keys] so they name the key the user really presses.
///
/// Decided by [defaultTargetPlatform], which tests can override.
abstract final class AppShortcuts {
  /// Whether the main modifier is Cmd (Apple platforms) rather than Ctrl.
  static bool get usesCommandKey =>
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.iOS;

  /// [key] with the platform's main modifier (and Shift when [shift]).
  static SingleActivator primary(
    LogicalKeyboardKey key, {
    bool shift = false,
  }) => SingleActivator(
    key,
    meta: usesCommandKey,
    control: !usesCommandKey,
    shift: shift,
  );

  /// The keys of a [primary] shortcut, for key-cap chips: `['⌘', 'K']` or
  /// `['Ctrl', 'K']`. Use `↩` for Enter.
  static List<String> keys(String key, {bool shift = false}) => usesCommandKey
      ? [if (shift) '⇧', '⌘', key]
      : ['Ctrl', if (shift) 'Shift', _name(key)];

  /// A [primary] shortcut as text for a tooltip: `⌘K`, `⇧⌘↩`, `Ctrl+K`,
  /// `Ctrl+Shift+Enter`.
  static String hint(String key, {bool shift = false}) => usesCommandKey
      ? keys(key, shift: shift).join()
      : keys(key, shift: shift).join('+');

  /// The Control key's label: `⌃` on a Mac, `Ctrl` elsewhere.
  static String get controlLabel => usesCommandKey ? '⌃' : 'Ctrl';

  static String _name(String key) => key == '↩' ? 'Enter' : key;

  /// The shortcuts of [menus] (and their submenus and groups) as bindings
  /// for [CallbackShortcuts]. The macOS menu bar handles these itself;
  /// other platforms have no menu bar, so the same definitions are bound
  /// here instead.
  static Map<ShortcutActivator, VoidCallback> bindingsFor(
    List<PlatformMenuItem> menus,
  ) {
    final bindings = <ShortcutActivator, VoidCallback>{};
    void visit(PlatformMenuItem item) {
      switch (item) {
        case PlatformMenu(:final menus):
          menus.forEach(visit);
        case PlatformMenuItemGroup(:final members):
          members.forEach(visit);
        case PlatformMenuItem(:final shortcut?, :final onSelected?):
          bindings[shortcut] = onSelected;
        default:
          break;
      }
    }

    menus.forEach(visit);
    return bindings;
  }
}
