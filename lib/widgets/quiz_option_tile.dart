import 'package:flutter/material.dart';

import '../design_system/tokens.dart';

enum QuizOptionResult { unanswered, correct, incorrect, notChosen }

/// One answer option. Results are shown by icon as well as colour.
class QuizOptionTile extends StatelessWidget {
  final String text;
  final QuizOptionResult result;
  final VoidCallback? onTap;

  const QuizOptionTile({
    super.key,
    required this.text,
    required this.result,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (color, icon, label) = switch (result) {
      QuizOptionResult.correct => (
        OscarDesignTokens.success,
        Icons.check_circle,
        'Correct answer',
      ),
      QuizOptionResult.incorrect => (
        OscarDesignTokens.error,
        Icons.cancel,
        'Your answer, incorrect',
      ),
      _ => (null, null, null),
    };

    return Material(
      color: color?.withValues(alpha: 0.15) ?? theme.colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(OscarDesignTokens.radiusXl),
        side: BorderSide(
          color: color ?? theme.colorScheme.outline,
          width: color == null ? 1 : 2,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(OscarDesignTokens.space4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              if (icon != null) Icon(icon, color: color, semanticLabel: label),
            ],
          ),
        ),
      ),
    );
  }
}
