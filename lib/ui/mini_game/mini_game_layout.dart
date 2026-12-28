import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/common/layout/default_layout.dart';
import 'package:quiz_monster/ui/common/widgets/section_app_bar.dart';

class MiniGameLayout extends ConsumerStatefulWidget {
  const MiniGameLayout({
    super.key,
    required this.title,
    required this.child,
    this.hideAppBar = false,
  });

  final String title;
  final Widget child;
  final bool hideAppBar;

  @override
  ConsumerState<MiniGameLayout> createState() =>
      _MiniGameLayoutState();
}

class _MiniGameLayoutState extends ConsumerState<MiniGameLayout> {
  Size? _size;
  late EdgeInsets _safeArea;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 상태바를 열 때의 일시적인 여백은 무시하고 회전·창 크기 변경 시 다시 측정한다.
    final media = MediaQuery.of(context);
    if (_size != media.size) {
      _size = media.size;
      _safeArea = media.viewPadding;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeServiceProvider);
    final media = MediaQuery.of(context);
    // 편집 시트와 가로 입력 패널에서만 키보드 높이를 반영한다.
    return MediaQuery(
      data: media.copyWith(
        padding: _safeArea,
        viewPadding: _safeArea,
        viewInsets: media.viewInsets.copyWith(bottom: 0),
      ),
      child: DefaultLayout(
        needPadding: false,
        backgroundColor: theme.color.canvas,
        appBar: widget.hideAppBar
            ? null
            : sectionAppBar(context, theme, widget.title),
        child: widget.child,
      ),
    );
  }
}
