import 'package:material_ui/material_ui.dart';

/// A settings row with a button: the button sits at the end of the row, or
/// under the text when the panel is too narrow for both (a split window),
/// where a ListTile's trailing button would leave no room for the text.
class SettingTile extends StatelessWidget {
  const SettingTile({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    required this.action,
  });

  final Widget leading;
  final Widget title;
  final Widget? subtitle;
  final Widget action;

  /// Narrower than this, the button goes under the text.
  static const stackBelow = 380.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth >= stackBelow) {
          return ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: leading,
            title: title,
            subtitle: subtitle,
            trailing: action,
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: leading,
              title: title,
              subtitle: subtitle,
            ),
            Padding(padding: const EdgeInsets.only(bottom: 4), child: action),
          ],
        );
      },
    );
  }
}
