// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'quiz_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Writes questions from the Oscar data; loading or failed when that is.

@ProviderFor(quizEngine)
final quizEngineProvider = QuizEngineProvider._();

/// Writes questions from the Oscar data; loading or failed when that is.

final class QuizEngineProvider
    extends
        $FunctionalProvider<
          AsyncValue<QuizEngine>,
          AsyncValue<QuizEngine>,
          AsyncValue<QuizEngine>
        >
    with $Provider<AsyncValue<QuizEngine>> {
  /// Writes questions from the Oscar data; loading or failed when that is.
  QuizEngineProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quizEngineProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quizEngineHash();

  @$internal
  @override
  $ProviderElement<AsyncValue<QuizEngine>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<QuizEngine> create(Ref ref) {
    return quizEngine(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<QuizEngine> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<QuizEngine>>(value),
    );
  }
}

String _$quizEngineHash() => r'b8e6a522fbe760060acf5cd54912e6e858c82983';

/// The time now. Override in tests.

@ProviderFor(quizClock)
final quizClockProvider = QuizClockProvider._();

/// The time now. Override in tests.

final class QuizClockProvider
    extends
        $FunctionalProvider<
          DateTime Function(),
          DateTime Function(),
          DateTime Function()
        >
    with $Provider<DateTime Function()> {
  /// The time now. Override in tests.
  QuizClockProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quizClockProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quizClockHash();

  @$internal
  @override
  $ProviderElement<DateTime Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DateTime Function() create(Ref ref) {
    return quizClock(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime Function()>(value),
    );
  }
}

String _$quizClockHash() => r'3895e4ae956604739f37f297c408a6da2434e4bd';

/// Randomness for building quizzes. Override with a seeded one in tests.

@ProviderFor(quizRandom)
final quizRandomProvider = QuizRandomProvider._();

/// Randomness for building quizzes. Override with a seeded one in tests.

final class QuizRandomProvider
    extends $FunctionalProvider<Random, Random, Random>
    with $Provider<Random> {
  /// Randomness for building quizzes. Override with a seeded one in tests.
  QuizRandomProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quizRandomProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quizRandomHash();

  @$internal
  @override
  $ProviderElement<Random> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Random create(Ref ref) {
    return quizRandom(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Random value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Random>(value),
    );
  }
}

String _$quizRandomHash() => r'de4ca9a42dbf60ed99b92928ac25e9c7897f23b9';

@ProviderFor(quizStore)
final quizStoreProvider = QuizStoreProvider._();

final class QuizStoreProvider
    extends
        $FunctionalProvider<
          QuizProgressStore,
          QuizProgressStore,
          QuizProgressStore
        >
    with $Provider<QuizProgressStore> {
  QuizStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quizStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quizStoreHash();

  @$internal
  @override
  $ProviderElement<QuizProgressStore> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  QuizProgressStore create(Ref ref) {
    return quizStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(QuizProgressStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<QuizProgressStore>(value),
    );
  }
}

String _$quizStoreHash() => r'733e23f54de2efd0abb984bb59a6c3de71642b96';

/// Mastery for every contest asked about, kept up to date.

@ProviderFor(quizMastery)
final quizMasteryProvider = QuizMasteryProvider._();

/// Mastery for every contest asked about, kept up to date.

final class QuizMasteryProvider
    extends
        $FunctionalProvider<
          AsyncValue<MasteryBook>,
          MasteryBook,
          Stream<MasteryBook>
        >
    with $FutureModifier<MasteryBook>, $StreamProvider<MasteryBook> {
  /// Mastery for every contest asked about, kept up to date.
  QuizMasteryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quizMasteryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quizMasteryHash();

  @$internal
  @override
  $StreamProviderElement<MasteryBook> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<MasteryBook> create(Ref ref) {
    return quizMastery(ref);
  }
}

String _$quizMasteryHash() => r'4ffc98f8d51ab8069f94909c258103aa8f044db9';

/// Every finished quiz, oldest first.

@ProviderFor(quizRuns)
final quizRunsProvider = QuizRunsProvider._();

/// Every finished quiz, oldest first.

final class QuizRunsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<QuizRun>>,
          List<QuizRun>,
          Stream<List<QuizRun>>
        >
    with $FutureModifier<List<QuizRun>>, $StreamProvider<List<QuizRun>> {
  /// Every finished quiz, oldest first.
  QuizRunsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quizRunsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quizRunsHash();

  @$internal
  @override
  $StreamProviderElement<List<QuizRun>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<QuizRun>> create(Ref ref) {
    return quizRuns(ref);
  }
}

String _$quizRunsHash() => r'f47297b18ebe627d691abeefe06c5f9670d27be9';

/// Whether today's daily five has been finished.

@ProviderFor(dailyDoneToday)
final dailyDoneTodayProvider = DailyDoneTodayProvider._();

/// Whether today's daily five has been finished.

final class DailyDoneTodayProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether today's daily five has been finished.
  DailyDoneTodayProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dailyDoneTodayProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dailyDoneTodayHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return dailyDoneToday(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$dailyDoneTodayHash() => r'e3b3086013f1f9276edf92afbccc9b609932c507';

/// The quiz being played, or null on the quiz home.
///
/// Keep-alive, so leaving the screen mid-quiz doesn't lose it. [QuizPlayer]
/// saves each answer as it is given, so quitting early keeps what was
/// learned.

@ProviderFor(QuizController)
final quizControllerProvider = QuizControllerProvider._();

/// The quiz being played, or null on the quiz home.
///
/// Keep-alive, so leaving the screen mid-quiz doesn't lose it. [QuizPlayer]
/// saves each answer as it is given, so quitting early keeps what was
/// learned.
final class QuizControllerProvider
    extends $NotifierProvider<QuizController, OscarQuiz?> {
  /// The quiz being played, or null on the quiz home.
  ///
  /// Keep-alive, so leaving the screen mid-quiz doesn't lose it. [QuizPlayer]
  /// saves each answer as it is given, so quitting early keeps what was
  /// learned.
  QuizControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quizControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quizControllerHash();

  @$internal
  @override
  QuizController create() => QuizController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OscarQuiz? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OscarQuiz?>(value),
    );
  }
}

String _$quizControllerHash() => r'0008cb983e4d7831d8e548015161b910151df873';

/// The quiz being played, or null on the quiz home.
///
/// Keep-alive, so leaving the screen mid-quiz doesn't lose it. [QuizPlayer]
/// saves each answer as it is given, so quitting early keeps what was
/// learned.

abstract class _$QuizController extends $Notifier<OscarQuiz?> {
  OscarQuiz? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<OscarQuiz?, OscarQuiz?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<OscarQuiz?, OscarQuiz?>,
              OscarQuiz?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
