import 'package:flutter/material.dart';
import 'package:quiz_monster/core/theme/color/app_color.dart';
import 'package:quiz_monster/core/theme/typo/typo.dart';

class AppTypo {
  /// Typo
  final Typo typo;

  /// Font Color
  final AppColor colors;
  Color get fontColor => colors.text;

  AppTypo({required this.typo, required this.colors});

  late final TextStyle quizTitle = subtitle1.copyWith(
    fontSize: 18,
    fontWeight: semiBold,
    color: colors.ink,
  );
  late final TextStyle quizSubtitle = body1.copyWith(
    fontWeight: regular,
    color: colors.subtext,
  );
  late final TextStyle number = headline1.copyWith(
    fontFamily: 'Roboto',
    fontWeight: FontWeight.w700,
    color: colors.ink,
  );
  late final TextStyle button = subtitle1.copyWith(
    fontWeight: semiBold,
    color: colors.onPrimary,
  );

  /// Font Weight
  late FontWeight light = typo.light;
  late FontWeight regular = typo.regular;
  late FontWeight semiBold = typo.semiBold;

  /// Headline
  late final TextStyle headline1 = TextStyle(
    height: 1.3,
    fontFamily: typo.name,
    fontWeight: typo.semiBold,
    fontSize: 32,
    color: fontColor,
  );
  late final TextStyle headline2 = TextStyle(
    height: 1.3,
    fontFamily: typo.name,
    fontWeight: typo.semiBold,
    fontSize: 30,
    color: fontColor,
  );
  late final TextStyle headline3 = TextStyle(
    height: 1.3,
    fontFamily: typo.name,
    fontWeight: typo.semiBold,
    fontSize: 28,
    color: fontColor,
  );
  late final TextStyle headline4 = TextStyle(
    height: 1.3,
    fontFamily: typo.name,
    fontWeight: typo.semiBold,
    fontSize: 26,
    color: fontColor,
  );
  late final TextStyle headline5 = TextStyle(
    height: 1.3,
    fontFamily: typo.name,
    fontWeight: typo.semiBold,
    fontSize: 24,
    color: fontColor,
  );
  late final TextStyle headline6 = TextStyle(
    height: 1.3,
    fontFamily: typo.name,
    fontWeight: typo.semiBold,
    fontSize: 20,
    color: fontColor,
  );

  /// Subtitle
  late final TextStyle subtitle1 = TextStyle(
    height: 1.3,
    fontFamily: typo.name,
    fontWeight: typo.regular,
    fontSize: 17,
    color: fontColor,
  );
  late final TextStyle subtitle2 = TextStyle(
    height: 1.3,
    fontFamily: typo.name,
    fontWeight: typo.regular,
    fontSize: 16,
    color: fontColor,
  );

  /// Body
  late final TextStyle body1 = TextStyle(
    height: 1.3,
    fontFamily: typo.name,
    fontWeight: typo.light,
    fontSize: 14,
    color: fontColor,
  );
  late final TextStyle body2 = TextStyle(
    height: 1.3,
    fontFamily: typo.name,
    fontWeight: typo.light,
    fontSize: 13,
    color: fontColor,
  );
  late final TextStyle body3 = TextStyle(
    height: 1.3,
    fontFamily: typo.name,
    fontWeight: typo.light,
    fontSize: 12,
    color: fontColor,
  );
}
