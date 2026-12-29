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

class MiniGameShortcuts extends ConsumerWidget {
  const MiniGameShortcuts({
    super.key,
    required this.items,
    this.sidebar = false,
  });
  final bool sidebar;

  final List<MiniGameShortcut> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (items.isEmpty) return const SizedBox.shrink();
    final theme = ref.watch(themeServiceProvider);
    final style = DefaultTextStyle.of(context).style.merge(
      theme.typo.quizSubtitle.copyWith(
        color: theme.color.ink,
        fontWeight: theme.typo.semiBold,
      ),
    );
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final space = box.maxWidth - 2 * theme.layout.pagePadding;
        final fourColumnWidth = (space - 3 * _gap) / 4;
        // 기본 글자 5자, 확대 글자 3자를 한 줄에 놓을 수 있는 폭을 확보한다.
        final minWidth = math.max(
          72.0,
          scaler.scale(style.fontSize!) * 3,
        );
        final columns = sidebar
            ? 2
            : (fourColumnWidth >= minWidth ? 4 : 3);
        final width = (space - (columns - 1) * _gap) / columns;
        final painter = TextPainter(
          textDirection: Directionality.of(context),
          textScaler: scaler,
          maxLines: 2,
          ellipsis: '…',
        );
        final labels = <Widget>[];
        var height = 0.0;
        for (final item in items) {
          final name = _wrapName(item.label, style, painter, width);
          final label = Text(
            name,
            semanticsLabel: item.label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: style,
          );
          labels.add(
            painter.didExceedMaxLines
                ? Tooltip(
                    message: item.label,
                    excludeFromSemantics: true,
                    child: label,
                  )
                : label,
          );
          height = math.max(height, painter.height);
        }
        painter.dispose();
        return _ShortcutPages(
          items: items,
          sidebar: sidebar,
          columns: columns,
          theme: theme,
          labels: labels,
          labelHeight: height.ceilToDouble(),
        );
      },
    );
  }

  // 한 줄을 넘으면 두 단어 사이에서 우선 줄바꿈하고, 긴 단어는 글자 단위로 감싼다.
  String _wrapName(
    String name,
    TextStyle style,
    TextPainter painter,
    double width,
  ) {
    painter.text = TextSpan(text: name, style: style);
    painter.layout();
    if (painter.width <= width) return name;

    var best = name;
    var bestWidth = double.infinity;
    for (final space in ' '.allMatches(name)) {
      final candidate = name.replaceRange(
        space.start,
        space.end,
        '\n',
      );
      painter.text = TextSpan(text: candidate, style: style);
      painter.layout();
      if (painter.width <= width && painter.width < bestWidth) {
        best = candidate;
        bestWidth = painter.width;
      }
    }
    painter.text = TextSpan(text: best, style: style);
    painter.layout(maxWidth: width);
    return best;
  }
}

const _gap = 10.0;

class _ShortcutPages extends StatefulWidget {
  const _ShortcutPages({
    required this.items,
    required this.sidebar,
    required this.columns,
    required this.theme,
    required this.labels,
    required this.labelHeight,
  });

  final List<MiniGameShortcut> items;
  final bool sidebar;
  final int columns;
  final AppTheme theme;
  final List<Widget> labels;
  final double labelHeight;

  @override
  State<_ShortcutPages> createState() => _ShortcutPagesState();
}

class _ShortcutPagesState extends State<_ShortcutPages> {
  int get _columns => widget.columns;
  int get _rows => widget.sidebar
      ? (widget.items.length / _columns).ceil().clamp(2, 4)
      : 1;
  int get _capacity => _columns * _rows;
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
  void didUpdateWidget(_ShortcutPages oldWidget) {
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
    final theme = widget.theme;
    final inset = theme.layout.pagePadding;
    // 페이지 양쪽에 카드 간격을 반씩 배분하고 바깥 여백에서 그만큼 뺀다.
    final pageInset = _pageCount > 1 ? _gap / 2 : 0.0;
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
              ? _pageContent(0)
              : SizedBox(
                  height:
                      (_tileHeight + _labelGap + widget.labelHeight) *
                          _rows +
                      (_rows - 1) * _gap,
                  child: PageView.builder(
                    controller: _controller,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemCount: _pageCount,
                    itemBuilder: (_, i) => Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: pageInset,
                      ),
                      child: _pageContent(i),
                    ),
                  ),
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

  Widget _pageContent(int page) {
    if (!widget.sidebar) return _row(page);
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: _gap,
      children: [
        for (int i = 0; i < _rows; i++)
          if ((page * _rows + i) * _columns < widget.items.length)
            _row(page * _rows + i),
      ],
    );
  }

  Widget _row(int page) {
    return Row(
      spacing: _gap,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = page * _columns; i < (page + 1) * _columns; i++)
          if (i < widget.items.length)
            Expanded(child: _tile(i))
          else
            const Spacer(),
      ],
    );
  }

  Widget _tile(int index) {
    final item = widget.items[index];
    final theme = widget.theme;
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
            SizedBox(
              height: widget.labelHeight,
              child: widget.labels[index],
            ),
          ],
        ),
      ),
    );
  }
}
