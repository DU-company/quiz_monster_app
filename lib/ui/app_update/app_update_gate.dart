import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/data/models/app_update.dart';
import 'package:quiz_monster/ui/app_update/app_update_view_model.dart';
import 'package:quiz_monster/ui/app_update/update_mascot.dart';
import 'package:quiz_monster/ui/common/widgets/loading_widget.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';

class AppUpdateGate extends ConsumerStatefulWidget {
  final Widget child;

  const AppUpdateGate({super.key, required this.child});

  @override
  ConsumerState<AppUpdateGate> createState() => _AppUpdateGateState();
}

class _AppUpdateGateState extends ConsumerState<AppUpdateGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(appUpdateProvider.notifier).refresh());
    }
  }

  @override
  Future<bool> didPopRoute() async {
    final prompt = ref.read(appUpdateProvider).value;
    if (prompt == null) return false;
    if (!prompt.mandatory) {
      ref.read(appUpdateProvider.notifier).dismissOptional();
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(appUpdateProvider);
    final colors = ref.watch(themeServiceProvider).color;
    final update = result.value;
    // 필수일 때는 라우터 자체를 노출하지 않아 뒤로 가기나 딥 링크로 우회할 수 없다.
    return Stack(
      fit: StackFit.expand,
      children: [
        if (result.isLoading || update?.mandatory == true)
          ColoredBox(
            color: colors.primary,
            child: result.isLoading
                ? const Center(child: LoadingWidget())
                : null,
          )
        else
          ExcludeFocus(
            excluding: update != null,
            child: widget.child,
          ),
        if (update != null) ...[
          BackdropFilter(
            enabled: !update.mandatory,
            filter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
            child: ModalBarrier(
              color: colors.secondary.withValues(
                alpha: update.mandatory ? .19 : .59,
              ),
              dismissible: false,
            ),
          ),
          SafeArea(
            child: _UpdateDialog(
              key: ValueKey((update.latest, update.mandatory)),
              update: update,
            ),
          ),
        ],
      ],
    );
  }
}

class _UpdateDialog extends ConsumerStatefulWidget {
  final AppUpdate update;

  const _UpdateDialog({super.key, required this.update});

  @override
  ConsumerState<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends ConsumerState<_UpdateDialog> {
  bool _opening = false;
  bool _failed = false;

  Future<void> _open() async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _failed = false;
    });
    final opened = await ref
        .read(appUpdateProvider.notifier)
        .openStore();
    if (!mounted) return;
    setState(() {
      _opening = false;
      _failed = !opened;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final update = widget.update;
    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: UpdateMascot.width,
            child: Stack(
              children: [
                Container(
                  margin: const EdgeInsets.only(
                    top: UpdateMascot.cardTop,
                  ),
                  padding: EdgeInsets.fromLTRB(
                    20,
                    37,
                    20,
                    update.mandatory ? 20 : 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.canvas,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: colors.ink, width: 2.5),
                    boxShadow: [
                      BoxShadow(
                        color: colors.ink,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: _content(),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: UpdateMascot(mandatory: update.mandatory),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content() {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final update = widget.update;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Semantics(
            header: true,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 1,
                  child: Transform.rotate(
                    angle: -.03,
                    child: Container(
                      height: 10,
                      decoration: BoxDecoration(
                        color: colors.tertiary.withValues(alpha: .75),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
                Text(
                  update.title,
                  textAlign: TextAlign.center,
                  style: theme.typo.headline4.copyWith(
                    color: colors.ink,
                    fontSize: 25,
                    letterSpacing: -.9,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          update.message,
          textAlign: TextAlign.center,
          style: theme.typo.subtitle2.copyWith(
            color: colors.ink.withValues(alpha: .85),
            height: 1.52,
            letterSpacing: -.35,
          ),
        ),
        if (_failed) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              '스토어를 열지 못했어. 다시 시도하거나 스토어에서 퀴즈몬스터를 검색해 줘.',
              textAlign: TextAlign.center,
              style: theme.typo.quizSubtitle.copyWith(
                color: colors.primary,
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
        PrimaryButton(
          label: _opening
              ? '스토어 여는 중…'
              : update.mandatory
              ? '좋아, 업데이트할게'
              : '업데이트하고 한 판!',
          onPressed: _opening ? null : _open,
        ),
        if (!update.mandatory) ...[
          const SizedBox(height: 4),
          TextButton(
            onPressed: ref
                .read(appUpdateProvider.notifier)
                .dismissOptional,
            child: Text(
              '나중에 할래',
              style: theme.typo.subtitle2.copyWith(
                color: colors.subtext,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
