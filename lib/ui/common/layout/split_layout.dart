import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';

/// 좌우 영역을 균등하게 나누거나 [rightWidth]로 오른쪽 폭을 지정한다.
class SplitLayout extends ConsumerWidget {
  const SplitLayout({
    super.key,
    required this.left,
    required this.right,
    this.padding,
    this.dividerWidth,
    this.rightWidth,
    this.scrollRight = false,
  }) : rightFooter = null,
       assert(dividerWidth == null || dividerWidth >= 0);

  /// 왼쪽 게임판과 [rightFooter]를 고정하고 오른쪽 본문만 스크롤한다.
  const SplitLayout.sidebar({
    super.key,
    required this.left,
    required this.right,
    this.rightFooter,
    this.padding,
    this.dividerWidth,
    this.scrollRight = true,
  }) : rightWidth = _sidebarWidth,
       assert(dividerWidth == null || dividerWidth >= 0);

  final Widget left;
  final Widget right;
  final Widget? rightFooter;
  final EdgeInsetsGeometry? padding;

  /// 구분선 양쪽의 여백을 포함한 폭. 0이면 구분선도 생략한다.
  final double? dividerWidth;

  /// 바깥 패딩을 뺀 전체 폭을 받는다.
  final double Function(double width)? rightWidth;
  final bool scrollRight;

  static double _sidebarWidth(double width) =>
      (width * .34).clamp(300.0, 400.0);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final gap = theme.layout.pagePadding;
    final content = scrollRight
        ? SingleChildScrollView(
            primary: false,
            child: SizedBox(width: double.infinity, child: right),
          )
        : right;
    final panel = rightFooter == null
        ? content
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: content),
              SizedBox(height: theme.layout.gap),
              rightFooter!,
            ],
          );

    return Padding(
      padding: padding ?? EdgeInsets.all(gap),
      child: LayoutBuilder(
        builder: (_, box) {
          final divider = (dividerWidth ?? gap * 2).clamp(
            0.0,
            box.maxWidth,
          );
          final available = box.maxWidth - divider;
          final width =
              rightWidth?.call(box.maxWidth) ?? available / 2;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: left),
              if (divider > 0)
                VerticalDivider(
                  width: divider,
                  thickness: 1,
                  color: theme.color.divider,
                ),
              SizedBox(
                width: width.clamp(0.0, available),
                child: panel,
              ),
            ],
          );
        },
      ),
    );
  }
}
