import 'package:flutter/material.dart';

import '../models/quiz.dart';

/// The icon for a kind of question, or for a mix when [mode] is null.
IconData quizModeIcon(QuizMode? mode) => switch (mode) {
  null => Icons.shuffle,
  QuizMode.winner => Icons.emoji_events,
  QuizMode.film => Icons.movie,
  QuizMode.ceremony => Icons.calendar_today,
  QuizMode.record => Icons.leaderboard,
};
