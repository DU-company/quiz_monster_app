import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/provider/selected_quiz_provider.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/entities/quiz_entity.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/common/layout/split_layout.dart';
import 'package:quiz_monster/ui/common/widgets/error_message_widget.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/common/widgets/section_app_bar.dart';
import 'package:quiz_monster/ui/quiz/base/quiz_screen.dart';

enum SettingStep {
  level,
  pass,
  time,
  players,
  topic;

  bool supports(QuizType? type) => switch (type) {
    QuizType.image ||
    QuizType.question ||
    QuizType.fly => this == level || this == time,
    QuizType.pass => this == pass || this == time,
    QuizType.liar => this == players,
    QuizType.publicGood => this == players || this == topic,
    null => false,
  };
}

class SettingLayout extends ConsumerStatefulWidget {
  const SettingLayout({
    super.key,
    this.firstPage,
    required this.finalPage,
    required this.footer,
  });

  final SettingPage? firstPage;
  final SettingPage finalPage;
  final Widget footer;

  @override
  ConsumerState<SettingLayout> createState() => _SettingLayoutState();
}

class _SettingLayoutState extends ConsumerState<SettingLayout> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (!_controller.hasClients || _controller.page == index) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(index);
    } else {
      _controller.animateToPage(
        index,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final quiz = ref.watch(selectedQuizProvider);
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final pages = [
      if (widget.firstPage case final first?) first,
      widget.finalPage,
    ];
    if (quiz == null ||
        quiz.id <= 0 ||
        pages.any((page) => !page.step.supports(quiz.type))) {
      return DefaultLayout(
        child: ErrorMessageWidget(
          message: '퀴즈를 다시 선택해 주세요.',
          label: '홈으로',
          onTap: () => context.goNamed(QuizScreen.routeName),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final wide = context.isTabletLandscape && box.maxWidth >= 760;
        final canGoBack = !wide && _page > 0;
        return PopScope(
          canPop: !canGoBack,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && canGoBack) _select(0);
          },
          child: DefaultLayout(
            needPadding: false,
            backgroundColor: colors.canvas,
            appBar: sectionAppBar(
              context,
              theme,
              quiz.title,
              onBack: canGoBack ? () => _select(0) : null,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: wide ? 1040 : Breakpoints.mobile,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!wide && pages.length > 1)
                      _StepTabs(
                        pages: pages,
                        current: _page,
                        onSelect: _select,
                      ),
                    Expanded(
                      child: pages.length == 1
                          ? widget.finalPage
                          : wide
                          ? SplitLayout(
                              padding: const EdgeInsets.symmetric(
                                vertical: 24,
                              ),
                              dividerWidth: 32,
                              left: pages.first,
                              right: pages.last,
                            )
                          : PageView(
                              key: const PageStorageKey(
                                'quiz-setup-steps',
                              ),
                              controller: _controller,
                              physics:
                                  const NeverScrollableScrollPhysics(),
                              onPageChanged: (page) =>
                                  setState(() => _page = page),
                              children: pages,
                            ),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: theme.layout.pagePadding,
                        vertical: theme.layout.gap,
                      ),
                      child: wide
                          ? Center(
                              child: SizedBox(
                                width: 540,
                                child: widget.footer,
                              ),
                            )
                          : pages.length == 1
                          ? widget.footer
                          : AnimatedBuilder(
                              animation: _controller,
                              builder: (context, child) =>
                                  IgnorePointer(
                                    ignoring:
                                        _controller.hasClients &&
                                        (_controller.page ?? _page) !=
                                            _page,
                                    child: child,
                                  ),
                              child: _page == 0
                                  ? PrimaryButton(
                                      label: '다음',
                                      onPressed: () => _select(1),
                                    )
                                  : widget.footer,
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StepTabs extends ConsumerWidget {
  const _StepTabs({
    required this.pages,
    required this.current,
    required this.onSelect,
  });

  final List<SettingPage> pages;
  final int current;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: theme.layout.pagePadding,
      ),
      child: Row(
        spacing: 6,
        children: [
          for (final (index, page) in pages.indexed)
            Expanded(
              child: TextButton(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size(0, theme.layout.touchTarget),
                  shape: const RoundedRectangleBorder(),
                  overlayColor: theme.color.primary,
                ),
                onPressed: index < current
                    ? () => onSelect(index)
                    : null,
                child: Semantics(
                  selected: current == index,
                  label:
                      '설정 ${pages.length}단계 중 ${index + 1}단계, ${page.label}',
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: index <= current
                          ? theme.color.primary
                          : theme.color.divider,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SettingPage extends ConsumerWidget {
  const SettingPage({
    super.key,
    required this.step,
    required this.label,
    required this.body,
  });

  final SettingStep step;
  final String label;
  final Widget body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxHeight < 500;
        return SingleChildScrollView(
          key: PageStorageKey(step),
          padding: EdgeInsets.fromLTRB(
            theme.layout.pagePadding,
            compact ? 8 : 22,
            theme.layout.pagePadding,
            12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  label,
                  textAlign: context.isTabletLandscape
                      ? TextAlign.center
                      : TextAlign.start,
                  style: theme.typo.headline3.copyWith(
                    fontSize: compact ? 22 : 28,
                    color: theme.color.ink,
                    letterSpacing: -1,
                  ),
                ),
              ),
              SizedBox(height: compact ? 12 : 36),
              body,
            ],
          ),
        );
      },
    );
  }
}
