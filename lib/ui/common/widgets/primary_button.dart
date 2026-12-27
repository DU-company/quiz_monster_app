import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';

class PrimaryButton extends ConsumerWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;
  final bool keepColorsWhenDisabled;
  final Widget? child;
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
    this.keepColorsWhenDisabled = false,
    this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final layout = theme.layout;
    final fill = backgroundColor ?? colors.primary;
    // 기존 빨간 화면에서도 같은 색의 실행 버튼 경계를 구분한다.
    final onMatchingSurface =
        Scaffold.maybeOf(context)?.widget.backgroundColor == fill;

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: Size(layout.touchTarget, layout.buttonHeight),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(layout.buttonRadius),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: layout.gap,
        ),
        textStyle: theme.typo.button,
        backgroundColor: fill,
        foregroundColor: foregroundColor ?? colors.onPrimary,
        disabledBackgroundColor: keepColorsWhenDisabled
            ? fill
            : colors.mutedSurface,
        disabledForegroundColor: keepColorsWhenDisabled
            ? foregroundColor ?? colors.onPrimary
            : colors.subtext,
        side: BorderSide(
          color:
              borderColor ??
              (onMatchingSurface
                  ? colors.onPrimary
                  : Colors.transparent),
        ),
      ),
      child: child == null
          ? Text(label, textAlign: TextAlign.center)
          : Semantics(
              label: label,
              excludeSemantics: true,
              child: child,
            ),
    );
  }
}
