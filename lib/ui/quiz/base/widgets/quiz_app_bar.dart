import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_monster/core/theme/responsive/layout.dart';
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

    const toolbar = 48.0;
    final slogan = context.isTabletLandscape ? 104.0 : 92.0;
    const radius = 24.0;

    return SliverAppBar(
      pinned: true,
      automaticallyImplyLeading: false,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      backgroundColor: colors.primary,
      foregroundColor: colors.onPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: toolbar,
      expandedHeight: toolbar + slogan + radius,
      titleSpacing: theme.layout.pagePadding,
      title: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          'QUIZ MONSTER',
          semanticsLabel: '퀴즈몬스터',
          style: theme.typo.number.copyWith(
            fontSize: 14,
            color: colors.onPrimary,
          ),
        ),
      ),
      actions: [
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
        SizedBox(width: theme.layout.gap),
      ],
      // 슬로건은 제자리에 두고 시트가 올라오는 만큼만 가린다.
      flexibleSpace: Padding(
        padding: EdgeInsets.only(
          top: MediaQuery.paddingOf(context).top + toolbar,
          bottom: radius,
        ),
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: slogan,
            maxHeight: slogan,
            child: const QuizSlogan(),
          ),
        ),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(radius),
        child: Container(
          key: const ValueKey('home-sheet-edge'),
          height: radius,
          decoration: BoxDecoration(
            color: colors.canvas,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(radius),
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

/// 빨간 헤더 안에서 퀴몬과 슬로건을 한 줄에 배치한다.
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
                    fontSize: context.isTabletLandscape ? 32 : 26,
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
              width: context.isTabletLandscape ? 100 : 80,
              excludeFromSemantics: true,
            ),
          ],
        ),
      ),
    );
  }
}
