import 'package:material_ui/material_ui.dart';

/// "CodeFusion", with "Fusion" in the theme's primary color.
class BrandTitle extends StatelessWidget {
  const BrandTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text: 'Code',
        children: [
          TextSpan(
            text: 'Fusion',
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
        ],
      ),
    );
  }
}
