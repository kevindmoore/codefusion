import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/features/home/state/agent_question.dart';
import 'package:codefusion/features/home/state/pending_permission.dart';
import 'package:material_ui/material_ui.dart';

/// The agent's questions as a bubble: each question with the choices it
/// offers, a way to answer in the user's own words, and Send or Skip.
class QuestionCard extends StatefulWidget {
  const QuestionCard({
    super.key,
    required this.permission,
    required this.onAnswer,
    required this.onSkip,
  });

  final PendingPermission permission;

  /// Sends the answers: each question's text to what was chosen (several
  /// choices joined by ", ").
  final void Function(Map<String, String> answers) onAnswer;

  /// Declines to answer.
  final VoidCallback onSkip;

  @override
  State<QuestionCard> createState() => _QuestionCardState();
}

class _QuestionCardState extends State<QuestionCard> {
  late final List<AgentQuestion> _questions = AgentQuestion.parseAll(
    widget.permission.description,
  );

  /// Chosen option labels, per question index.
  late final List<Set<String>> _chosen = [for (final _ in _questions) {}];

  /// Whether "Other" is chosen, and what was typed, per question index.
  late final List<bool> _otherOn = [for (final _ in _questions) false];
  late final List<TextEditingController> _other = [
    for (final _ in _questions) TextEditingController(),
  ];

  @override
  void dispose() {
    for (final c in _other) {
      c.dispose();
    }
    super.dispose();
  }

  /// What the user answered to question [i]; empty when nothing yet.
  String _answerFor(int i) {
    final parts = [
      for (final o in _questions[i].options)
        if (_chosen[i].contains(o.label)) o.label,
      if (_otherOn[i] && _other[i].text.trim().isNotEmpty)
        _other[i].text.trim(),
    ];
    return parts.join(', ');
  }

  bool get _complete =>
      _questions.isNotEmpty &&
      [for (var i = 0; i < _questions.length; i++) _answerFor(i)]
          .every((a) => a.isNotEmpty);

  void _send() {
    widget.onAnswer({
      for (var i = 0; i < _questions.length; i++)
        _questions[i].question: _answerFor(i),
    });
  }

  void _toggle(int i, String label) {
    final multi = _questions[i].multiSelect;
    setState(() {
      if (multi) {
        if (!_chosen[i].remove(label)) _chosen[i].add(label);
      } else {
        _chosen[i]
          ..clear()
          ..add(label);
        _otherOn[i] = false;
      }
    });
  }

  void _toggleOther(int i) {
    final multi = _questions[i].multiSelect;
    setState(() {
      _otherOn[i] = !_otherOn[i];
      if (!multi && _otherOn[i]) _chosen[i].clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      elevation: 0,
      color: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.primary.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_questions.isEmpty)
              // Nothing readable to ask; show what came so it can be skipped.
              SelectableText(
                widget.permission.description,
                style: const TextStyle(
                  fontSize: 12,
                  fontFamily: 'monospace',
                  fontFamilyFallback: monoFallback,
                ),
              )
            else
              for (var i = 0; i < _questions.length; i++) ...[
                if (i > 0) const SizedBox(height: 14),
                _questionBlock(context, i),
              ],
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: widget.onSkip, child: const Text('Skip')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _complete ? _send : null,
                  child: const Text('Send answer'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _questionBlock(BuildContext context, int i) {
    final scheme = Theme.of(context).colorScheme;
    final q = _questions[i];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.help_outline, size: 16, color: scheme.primary),
            const SizedBox(width: 6),
            if (q.header.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  q.header,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: scheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            if (q.multiSelect)
              Text(
                'Choose any',
                style: TextStyle(fontSize: 11, color: scheme.outline),
              ),
          ],
        ),
        const SizedBox(height: 6),
        SelectableText(
          q.question,
          style: const TextStyle(fontSize: 13, height: 1.35),
        ),
        const SizedBox(height: 8),
        for (final option in q.options)
          _OptionTile(
            label: option.label,
            description: option.description,
            multi: q.multiSelect,
            selected: _chosen[i].contains(option.label),
            onTap: () => _toggle(i, option.label),
          ),
        _OptionTile(
          label: 'Other',
          description: '',
          multi: q.multiSelect,
          selected: _otherOn[i],
          onTap: () => _toggleOther(i),
        ),
        if (_otherOn[i])
          Padding(
            padding: const EdgeInsets.fromLTRB(36, 2, 0, 4),
            child: TextField(
              controller: _other[i],
              autofocus: true,
              minLines: 1,
              maxLines: 4,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                isDense: true,
                hintText: 'Type your answer',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
      ],
    );
  }
}

/// One choice: a radio or check mark, its label, and what it means.
class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.label,
    required this.description,
    required this.multi,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String description;
  final bool multi;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final icon = multi
        ? (selected ? Icons.check_box : Icons.check_box_outline_blank)
        : (selected ? Icons.radio_button_checked : Icons.radio_button_off);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(alpha: 0.10)
                : scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? scheme.primary : scheme.outline,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (description.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          description,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.3,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
