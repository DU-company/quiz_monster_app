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
  int _dragStartPage = 0;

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

  // 첫 쪽에서 아래로, 마지막 쪽에서 위로 당긴 경우에만 홈으로 넘긴다.
  bool _onScroll(ScrollNotification event) {
    if (event.depth != 0) return false;
    if (event is ScrollStartNotification) _dragStartPage = _page;
    if (event is OverscrollNotification &&
        event.dragDetails != null &&
        _dragStartPage ==
            (event.overscroll < 0 ? 0 : _pageCount - 1)) {
      Scrollable.maybeOf(
        context,
        axis: Axis.vertical,
      )?.position.pointerScroll(event.overscroll);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    final theme = ref.watch(themeServiceProvider);
    final inset = theme.layout.pagePadding;
    final label = theme.typo.quizSubtitle.copyWith(
      color: theme.color.ink,
      fontWeight: theme.typo.semiBold,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(inset, 0, inset, 15),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text(
                  '미니게임',
                  style: theme.typo.headline6.copyWith(
                    color: theme.color.ink,
                  ),
                ),
              ),
              if (_pageCount > 1) _controls(theme),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: _pageCount == 1
              ? _pageContent(0, theme, label)
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final width =
                        (constraints.maxWidth -
                            _gap * (_columns - 1)) /
                        _columns;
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
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _onScroll,
                        child: PageView.builder(
                          controller: _controller,
                          scrollDirection: Axis.vertical,
                          physics: const ClampingScrollPhysics(),
                          onPageChanged: (i) =>
                              setState(() => _page = i),
                          itemCount: _pageCount,
                          itemBuilder: (_, i) =>
                              _pageContent(i, theme, label),
                        ),
                      ),
                    );
                  },
                ),
        ),
        const SizedBox(height: 22),
        if (!widget.sidebar)
          ColoredBox(
            color: theme.color.mutedSurface,
            child: const SizedBox(height: 7),
          ),
      ],
    );
  }

  // 세로 뷰포트는 모든 쪽에서 글자가 가장 길게 줄바꿈되는 높이를 쓴다.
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

  Widget _controls(AppTheme theme) {
    Widget arrow(bool up) {
      final target = _page + (up ? -1 : 1);
      final enabled = target >= 0 && target < _pageCount;
      return IconButton(
        tooltip: up ? '이전 미니게임' : '다음 미니게임',
        onPressed: enabled ? () => _moveTo(target) : null,
        constraints: BoxConstraints.tight(
          Size.square(theme.layout.touchTarget),
        ),
        icon: CircleAvatar(
          radius: 16,
          backgroundColor: theme.color.mutedSurface,
          foregroundColor: enabled
              ? theme.color.ink
              : theme.color.inactive,
          child: Icon(
            up ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${_page + 1} / $_pageCount',
          semanticsLabel: '총 $_pageCount쪽 중 ${_page + 1}쪽',
          style: theme.typo.number.copyWith(fontSize: 13),
        ),
        arrow(true),
        arrow(false),
      ],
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
