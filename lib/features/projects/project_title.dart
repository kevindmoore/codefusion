import 'package:codefusion/app/app_theme.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// A project's name in the projects list: larger and bolder than the chat
/// titles under it, so each project reads as a heading. The color comes from
/// the row, which tints the selected project.
class ProjectTitle extends StatelessWidget {
  const ProjectTitle({super.key, required this.project});

  final Project project;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (project.isFavorite)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Icon(Icons.star, size: 16, color: context.cfColors.modified),
          ),
        Expanded(
          child: Text(
            project.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
