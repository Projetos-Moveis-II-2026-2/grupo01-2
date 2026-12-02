import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'dart:math';

import '../../data/mock_data.dart';
import '../../models/activity_record.dart';
import '../../models/app_avatar.dart';
import '../../models/difficulty.dart';
import '../../models/math_question.dart';
import '../../providers/user_progress_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/math_error_dialog.dart';

/// Tela de exercícios de uma operação (Adição ou Subtração) com nível
/// de dificuldade selecionado.
///
/// Cada questão segue uma tentativa discreta: apresenta o estímulo, recebe
/// uma resposta e mostra uma consequência imediata. Um erro oferece uma
/// dica visual e mantém a questão aberta para nova tentativa.
class MathExerciseScreen extends StatefulWidget {
  final MathOperation operation;
  final Difficulty difficulty;

  const MathExerciseScreen({
    super.key,
    required this.operation,
    required this.difficulty,
  });

  @override
  State<MathExerciseScreen> createState() => _MathExerciseScreenState();
}

class _MathExerciseScreenState extends State<MathExerciseScreen> {
  late List<MathQuestion> _questions;

  int _currentIndex = 0;
  int _correctCount = 0;
  int _independentCorrectAnswers = 0;
  int _assistedCorrectAnswers = 0;
  int _incorrectAttempts = 0;
  bool _answered = false;
  bool _showHint = false;
  bool _usedHint = false;
  bool _activityRecorded = false;

  @override
  void initState() {
    super.initState();
    _questions = MockData.mathQuestions(
      widget.operation,
      widget.difficulty,
    );
  }

  MathQuestion get _currentQuestion => _questions[_currentIndex];
  bool get _isLastQuestion => _currentIndex == _questions.length - 1;

  void _selectOption(int option) {
    if (_answered) return;

    final isCorrect = option == _currentQuestion.correctAnswer;
    // Exibir o diálogo somente no PRIMEIRO erro desta pergunta.
    final showErrorDialog = !isCorrect;

    setState(() {
      if (isCorrect) {
        _answered = true;
        _correctCount++;
        if (_usedHint) {
          _assistedCorrectAnswers++;
        } else {
          _independentCorrectAnswers++;
        }
      } else {
        _showHint = false;
        _usedHint = true;
        _incorrectAttempts++;
      }
    });

    // O feedback embutido continua visível depois que a criança fecha o popup.
    if (showErrorDialog) {
      _showErrorDialog();
    }
  }

  Future<void> _showErrorDialog() async {
    final profile = context.read<UserProgressProvider>().profile;
    final AppAvatar? avatar =
        profile.avatarChosen ? AppAvatar.byId(profile.avatarId) : null;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => MathErrorDialog(
        avatar: avatar,
        hint: _currentQuestion.hint,
      ),
    );

    if (!mounted) return;
    setState(() => _showHint = true);
  }

  Future<void> _nextQuestion() async {
    if (_isLastQuestion) {
      await _showSummary();
      return;
    }
    setState(() {
      _currentIndex++;
      _answered = false;
      _showHint = false;
      _usedHint = false;
    });
  }

  Future<void> _showSummary() async {
    final pointsEarned = _independentCorrectAnswers *
            UserProgressProvider.independentAnswerPoints +
        _assistedCorrectAnswers * UserProgressProvider.assistedAnswerPoints;
    final record = ActivityRecord(
      activityId: '${widget.operation.activityId}_${widget.difficulty.name}',
      activityName: '${widget.operation.label} (${widget.difficulty.label})',
      completedAt: DateTime.now(),
      pointsEarned: pointsEarned,
      independentCorrectAnswers: _independentCorrectAnswers,
      assistedCorrectAnswers: _assistedCorrectAnswers,
      incorrectAttempts: _incorrectAttempts,
    );
    final earnedTokens = UserProgressProvider.tokensEarnedFor(record);

    if (!_activityRecorded) {
      // Evita créditos repetidos caso o resumo seja solicitado duas vezes.
      _activityRecorded = true;
      await context.read<UserProgressProvider>().completeActivity(record);
    }
    if (!mounted) return;
    final progress = context.read<UserProgressProvider>();

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Fim da atividade!'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Você acertou $_correctCount de ${_questions.length} '
                  'perguntas de ${widget.operation.label.toLowerCase()}.',
                ),
                const SizedBox(height: 8),
                Text(
                  'Nível: ${widget.difficulty.label}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.reward.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.reward),
                  ),
                  child: Column(
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.4, end: 1),
                        duration: const Duration(milliseconds: 500),
                        curve: Curves.elasticOut,
                        builder: (_, scale, child) => Transform.scale(
                          scale: scale,
                          child: child,
                        ),
                        child: const Icon(
                          Icons.toll_rounded,
                          color: AppColors.textPrimary,
                          size: 40,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '+$earnedTokens ${earnedTokens == 1 ? 'ficha' : 'fichas'}!',
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: AppColors.textPrimary,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Saldo agora: ${progress.tokenBalance} '
                        '${progress.tokenBalance == 1 ? 'ficha' : 'fichas'}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '+$pointsEarned pontos de desempenho',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Text(progress.storageMessage ?? 'Seu progresso foi salvo.'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                Navigator.of(context).pop();
              },
              child: const Text('Voltar'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                setState(() {
                  final random = Random();
                  _questions = MockData.mathQuestions(
                    widget.operation,
                    widget.difficulty,
                  ).map((question) {
                    final shuffledOptions = List<int>.from(question.options)
                      ..shuffle(random);
                    return MathQuestion(
                      prompt: question.prompt,
                      hint: question.hint,
                      options: shuffledOptions,
                      correctAnswer: question.correctAnswer,
                      difficulty: question.difficulty,
                    );
                  }).toList()
                    ..shuffle(random);
                  _currentIndex = 0;
                  _correctCount = 0;
                  _independentCorrectAnswers = 0;
                  _assistedCorrectAnswers = 0;
                  _incorrectAttempts = 0;
                  _answered = false;
                  _showHint = false;
                  _usedHint = false;
                  _activityRecorded = false;
                });
              },
              child: const Text('Praticar de novo'),
            ),
          ],
        );
      },
    );
  }

  Color? _optionColor(int option) {
    if (_answered && option == _currentQuestion.correctAnswer) {
      return AppColors.primary;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final diffColor = Color(widget.difficulty.colorValue);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.operation.label),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Chip(
              label: Text(
                widget.difficulty.label,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: diffColor,
                ),
              ),
              backgroundColor: diffColor.withValues(alpha: 0.15),
              side: BorderSide.none,
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LinearProgressIndicator(
              value: (_currentIndex + 1) / _questions.length,
              backgroundColor: AppColors.primaryLight,
              color: diffColor,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Pergunta ${_currentIndex + 1} de ${_questions.length}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Chip(
                  avatar: const Icon(
                    Icons.toll_rounded,
                    color: AppColors.textPrimary,
                    size: 18,
                  ),
                  label: Text(
                    '$_correctCount ${_correctCount == 1 ? 'ficha' : 'fichas'} ao finalizar',
                  ),
                  backgroundColor: AppColors.reward.withValues(alpha: 0.28),
                  side: BorderSide.none,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  _currentQuestion.prompt,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = constraints.maxWidth >= 700 ? 4 : 2;
                  final childAspectRatio =
                      constraints.maxHeight < 420 ? 2.2 : 1.6;
                  return GridView.count(
                    crossAxisCount: crossAxisCount,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: childAspectRatio,
                    children: _currentQuestion.options.map((option) {
                      final color = _optionColor(option);
                      return _OptionButton(
                        value: option,
                        color: color,
                        onTap: _answered ? null : () => _selectOption(option),
                      );
                    }).toList(),
                  );
                },
              ),
            ),
            if (_showHint || _answered)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ExerciseFeedback(
                  isHint: !_answered,
                  message: _answered
                      ? (_usedHint
                          ? 'Boa! Acertou com a dica. +1 ficha ao finalizar!'
                          : 'Muito bem! +1 ficha ao finalizar!')
                      : '${_currentQuestion.hint}. Tente novamente.',
                ),
              ),
            if (_answered)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: PrimaryButton(
                  label: _isLastQuestion ? 'Finalizar' : 'Próxima',
                  onPressed: () => _nextQuestion(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _OptionButton extends StatelessWidget {
  final int value;
  final Color? color;
  final VoidCallback? onTap;

  const _OptionButton({
    required this.value,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final background = color ?? AppColors.surface;
    const foreground = AppColors.textPrimary;

    return Semantics(
      button: true,
      label: 'R\$ $value',
      selected: color != null,
      enabled: onTap != null,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(18),
        elevation: color == null ? 1 : 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: color ?? AppColors.border,
                width: 2,
              ),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (color != null) ...[
                  const Icon(Icons.check_circle_outline, size: 21),
                  const SizedBox(width: 6),
                ],
                Text(
                  'R\$ $value',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: foreground,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExerciseFeedback extends StatelessWidget {
  final bool isHint;
  final String message;

  const _ExerciseFeedback({required this.isHint, required this.message});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: isHint ? AppColors.secondaryLight : AppColors.primaryLight,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(
              isHint ? Icons.lightbulb_outline : Icons.check_circle,
              color: AppColors.textPrimary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
