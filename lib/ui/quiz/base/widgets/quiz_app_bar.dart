import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/quiz_model.dart';
import 'package:quiz_monster/ui/settings/settings_screen.dart';
import 'package:quiz_monster/ui/wishlist/wishlist_screen.dart';

class QuizAppBar extends ConsumerWidget {
  const QuizAppBar(this.items, {super.key, this.loadFailed = false});

  final List<QuizModel>? items;
  final bool loadFailed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;

    return PinnedHeaderSliver(
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: ColoredBox(
          color: colors.primary,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.only(
                left: theme.layout.pagePadding,
                right: theme.layout.gap,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'QUIZ MONSTER',
                        semanticsLabel: '퀴즈몬스터',
                        style: theme.typo.number.copyWith(
                          fontSize: 14,
                          color: colors.onPrimary,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '찜한 퀴즈',
                    color: colors.onPrimary,
                    icon: const Icon(CupertinoIcons.heart),
                    onPressed: () => _openWishlist(context),
                  ),
                  IconButton(
                    tooltip: '환경설정',
                    color: colors.onPrimary,
                    icon: const Icon(CupertinoIcons.gear, size: 26),
                    onPressed: () =>
                        context.pushNamed(SettingsScreen.routeName),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openWishlist(BuildContext context) {
    if (items == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              loadFailed
                  ? '퀴즈 목록을 다시 불러온 뒤 찜을 확인해 주세요.'
                  : '퀴즈 목록을 불러오고 있어요.',
            ),
          ),
        );
      return;
    }
    context.pushNamed(WishlistScreen.routeName, extra: items);
  }
}

/// 목록을 내릴 때 슬로건과 눈은 스크롤되고 상단 메뉴는 남는다.
class QuizSlogan extends ConsumerWidget {
  const QuizSlogan({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final inset = theme.layout.pagePadding;
    return ColoredBox(
      color: theme.color.primary,
      child: Padding(
        padding: EdgeInsets.fromLTRB(inset, 10, inset, 20),
        child: Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  "WHO'S DRUNK?\nLET'S PLAY!",
                  style: theme.typo.number.copyWith(
                    fontSize: 26,
                    fontWeight: FontWeight.w500,
                    height: 1.12,
                    color: theme.color.onPrimary,
                  ),
                ),
              ),
            ),
            SizedBox(width: theme.layout.gap),
            SvgPicture.asset(
              'assets/img/eyes2.svg',
              width: 80,
              excludeFromSemantics: true,
            ),
          ],
        ),
      ),
    );
  }
}
