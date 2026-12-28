import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:quiz_monster/core/theme/app_theme.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';

class MiniGameShortcut {
  const MiniGameShortcut({
    required this.label,
    required this.asset,
    required this.onTap,
  });

  final String label;
  final String asset;
  final VoidCallback onTap;
}

class MiniGameShortcuts extends ConsumerStatefulWidget {
  const MiniGameShortcuts({
    super.key,
    required this.items,
    this.sidebar = false,
  });
  final bool sidebar;

  final List<MiniGameShortcut> items;

  @override
  ConsumerState<MiniGameShortcuts> createState() =>
      _MiniGameShortcutsState();
}

class _MiniGameShortcutsState
    extends ConsumerState<MiniGameShortcuts> {
  int get _columns => widget.sidebar ? 2 : 4;
  int get _rows => widget.sidebar
      ? (widget.items.length / _columns).ceil().clamp(2, 4)
      : 1;
  int get _capacity => _columns * _rows;
  static const _gap = 10.0;
  double get _tileHeight => widget.sidebar
      ? switch (_rows) {
          2 => 118,
          3 => 82,
          _ => 62,
        }
      : 69;
  static const _labelGap = 9.0;

  final _controller = PageController(keepPage: false);
  int _page = 0;

  int get _pageCount => (widget.items.length / _capacity).ceil();

  @override
  void didUpdateWidget(MiniGameShortcuts oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_page >= _pageCount) _page = math.max(0, _pageCount - 1);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _moveTo(int page) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(
        page,
        duration: const Duration(milliseconds: 190),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    final theme = ref.watch(themeServiceProvider);
    final inset = theme.layout.pagePadding;
    // 페이지 양쪽에 카드 간격을 반씩 배분하고 바깥 여백에서 그만큼 뺀다.
    final pageInset = _pageCount > 1 ? _gap / 2 : 0.0;
    final label = theme.typo.quizSubtitle.copyWith(
      color: theme.color.ink,
      fontWeight: theme.typo.semiBold,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(inset, 0, inset, 15),
          child: Semantics(
            header: true,
            child: Text(
              '미니게임',
              style: theme.typo.headline6.copyWith(
                color: theme.color.ink,
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: inset - pageInset,
          ),
          child: _pageCount == 1
              ? _pageContent(0, theme, label)
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final width =
                        constraints.maxWidth / _columns - _gap;
                    return SizedBox(
                      height:
                          (_tileHeight +
                                  _labelGap +
                                  _labelHeight(
                                    context,
                                    label,
                                    width,
                                  )) *
                              _rows +
                          (_rows - 1) * _gap,
                      child: PageView.builder(
                        controller: _controller,
                        scrollDirection: Axis.horizontal,
                        onPageChanged: (i) =>
                            setState(() => _page = i),
                        itemCount: _pageCount,
                        itemBuilder: (_, i) => Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: pageInset,
                          ),
                          child: _pageContent(i, theme, label),
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (_pageCount > 1)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: _pageIndicator(theme),
          )
        else
          const SizedBox(height: 22),
        if (!widget.sidebar)
          ColoredBox(
            color: theme.color.mutedSurface,
            child: const SizedBox(height: 7),
          ),
      ],
    );
  }

  // 좌우로 넘겨도 홈의 높이가 바뀌지 않도록 가장 긴 라벨을 기준으로 잡는다.
  double _labelHeight(
    BuildContext context,
    TextStyle style,
    double width,
  ) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    var height = 0.0;
    for (final item in widget.items) {
      painter.text = TextSpan(text: item.label, style: style);
      painter.layout(maxWidth: width);
      height = math.max(height, painter.height);
    }
    painter.dispose();
    return height.ceilToDouble();
  }

  Widget _pageIndicator(AppTheme theme) {
    String pageLabel(int index) => '총 $_pageCount쪽 중 ${index + 1}쪽';
    final hasPrevious = _page > 0;
    final hasNext = _page + 1 < _pageCount;
    return Semantics(
      excludeSemantics: true,
      label: '미니게임 페이지',
      value: pageLabel(_page),
      increasedValue: hasNext ? pageLabel(_page + 1) : null,
      decreasedValue: hasPrevious ? pageLabel(_page - 1) : null,
      onIncrease: hasNext ? () => _moveTo(_page + 1) : null,
      onDecrease: hasPrevious ? () => _moveTo(_page - 1) : null,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 6,
        children: [
          for (var i = 0; i < _pageCount; i++)
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i == _page
                    ? theme.color.primary
                    : theme.color.inactive.withValues(alpha: 0.45),
              ),
              child: const SizedBox.square(dimension: 7),
            ),
        ],
      ),
    );
  }

  Widget _pageContent(int page, AppTheme theme, TextStyle label) {
    if (!widget.sidebar) return _row(page, theme, label);
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: _gap,
      children: [
        for (int i = 0; i < _rows; i++)
          if ((page * _rows + i) * _columns < widget.items.length)
            _row(page * _rows + i, theme, label),
      ],
    );
  }

  Widget _row(int page, AppTheme theme, TextStyle label) {
    return Row(
      spacing: _gap,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = page * _columns; i < (page + 1) * _columns; i++)
          if (i < widget.items.length)
            Expanded(child: _tile(widget.items[i], theme, label))
          else
            const Spacer(),
      ],
    );
  }

  Widget _tile(
    MiniGameShortcut item,
    AppTheme theme,
    TextStyle label,
  ) {
    final size = widget.sidebar
        ? 44.0
        : theme.layout.shortcutIconSize;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: item.onTap,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        borderRadius: BorderRadius.circular(theme.layout.gap),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              alignment: Alignment.center,
              height: _tileHeight,
              decoration: BoxDecoration(
                color: theme.color.mutedSurface,
                borderRadius: BorderRadius.circular(theme.layout.gap),
              ),
              child: SvgPicture.asset(
                item.asset,
                width: size,
                height: size,
                excludeFromSemantics: true,
              ),
            ),
            const SizedBox(height: _labelGap),
            Text(
              item.label,
              textAlign: TextAlign.center,
              style: label,
            ),
          ],
        ),
      ),
    );
  }
}
