import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quiz_monster/core/theme/theme_provider.dart';
import 'package:quiz_monster/ui/common/widgets/primary_button.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_state.dart';
import 'package:quiz_monster/ui/mini_game/draw/view_model/draw_view_model.dart';
import 'package:quiz_monster/ui/mini_game/draw/widgets/wheel_weight_editor.dart';

const drawEditorMinHeight = 198.0;

// 키보드 위에서 시트와 원판·추첨기가 같은 높이를 기준으로 공간을 나눈다.
double drawSheetHeight(
  BuildContext context,
  bool weights,
  int count,
) {
  final height = MediaQuery.sizeOf(context).height;
  if (weights) {
    return math.min(
      height * .58,
      math.max(238.0, 140.0 + 52 * count),
    );
  }
  final keyboard = MediaQuery.viewInsetsOf(context).bottom;
  final visible = height - keyboard;
  // 키보드가 열리면 앱바·고정 배너 아래에 미리보기 공간을 남긴다.
  final available = keyboard > 0
      ? math.min(visible * .55, visible - 320)
      : visible * .55;
  return math.min(
    count <= 2 ? 250.0 : 328.0,
    math.max(drawEditorMinHeight, available),
  );
}

class DrawEditorSheet extends ConsumerStatefulWidget {
  const DrawEditorSheet({
    super.key,
    required this.game,
    this.onTabChanged,
    this.inlineAction,
  });
  final DrawGame game;
  // 가로에서는 같은 편집기를 바텀시트 대신 조작 패널에 둔다.
  final Widget? inlineAction;
  final ValueChanged<bool>? onTabChanged;

  @override
  ConsumerState<DrawEditorSheet> createState() =>
      _DrawEditorSheetState();
}

class _DrawEditorSheetState extends ConsumerState<DrawEditorSheet> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  final _inputScroll = ScrollController();
  int? _editing;
  String? _error;
  List<Key>? _rowKeys;

  DrawState get _state =>
      ref.read(drawViewModelProvider(widget.game));
  DrawViewModel get _model =>
      ref.read(drawViewModelProvider(widget.game).notifier);

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    _inputScroll.dispose();
    super.dispose();
  }

  void _selectTab(bool weights) {
    if (weights == (_rowKeys != null)) return;
    _focus.unfocus();
    setState(() {
      _rowKeys = weights
          ? List.generate(_state.entries.length, (_) => UniqueKey())
          : null;
    });
    widget.onTabChanged?.call(weights);
  }

  void _adjust(List<int> values) =>
      _model.setEntries(_state.entries, multipliers: values);

  void _reorder(int from, int to) {
    if (to > from) to--;
    if (to == from) return;
    final state = _state;
    final order = List.generate(state.entries.length, (i) => i);
    order.insert(to, order.removeAt(from));
    final keys = _rowKeys!;
    // 동명이인도 배수와 수정 중인 초안이 같은 행을 따라간다.
    setState(() {
      _rowKeys = [for (final i in order) keys[i]];
      if (_editing != null) _editing = order.indexOf(_editing!);
    });
    _model.setEntries(
      [for (final i in order) state.entries[i]],
      multipliers: [for (final i in order) state.multipliers[i]],
    );
  }

  void _edit(int index, String name) {
    setState(() {
      _editing = index;
      _error = null;
      _controller.value = TextEditingValue(
        text: name,
        selection: TextSelection(
          baseOffset: 0,
          extentOffset: name.length,
        ),
      );
    });
    _inputScroll.jumpTo(0);
    _focus.requestFocus();
  }

  void _remove(int? index) {
    final state = _state;
    final entries = [...state.entries];
    final weights = [...state.multipliers];
    if (index == null) {
      entries.clear();
      weights.clear();
    } else {
      entries.removeAt(index);
      if (weights.isNotEmpty) weights.removeAt(index);
    }
    _model.setEntries(entries, multipliers: weights);
    setState(() {
      if (index == null || index == _editing) {
        _controller.clear();
        _editing = null;
        _error = null;
      } else if (_editing != null && index < _editing!) {
        _editing = _editing! - 1;
      }
    });
  }

  void _submit() {
    final value = _controller.text;
    final error = drawEntryError(widget.game, value);
    _focus.requestFocus();
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final state = _state;
    final entries = [...state.entries];
    final weights = [...state.multipliers];
    final index = _editing;
    if (index == null) {
      entries.add(value.trim());
      if (widget.game == DrawGame.wheel) weights.add(1);
    } else {
      entries[index] = value.trim();
    }
    _model.setEntries(entries, multipliers: weights);
    setState(() {
      _controller.clear();
      _editing = null;
      _error = null;
    });
    if (_inputScroll.hasClients) _inputScroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(drawViewModelProvider(widget.game));
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final keys = _rowKeys;
    final count = state.entries.length;
    final weights = keys != null;
    final inline = widget.inlineAction != null;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: inline || weights
              ? 0
              : MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: inline
              ? null
              : drawSheetHeight(context, weights, count),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              inline ? 0 : theme.layout.pagePadding,
              6,
              inline ? 0 : theme.layout.pagePadding,
              inline ? 0 : 10,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.game == DrawGame.wheel)
                  _EditorTabs(
                    weights: weights,
                    onSelect: count > 0 ? _selectTab : null,
                  )
                else
                  SizedBox(
                    height: 46,
                    child: Center(
                      child: Text(
                        '이름 편집',
                        style: theme.typo.headline6.copyWith(
                          color: colors.ink,
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: keys != null
                      ? WheelWeightEditor(
                          labels: state.labels,
                          rowKeys: keys,
                          values: state.multipliers,
                          onChanged: _adjust,
                          onReorder: _reorder,
                        )
                      : _input(state.entries),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    if (count > 0) ...[
                      Expanded(
                        child: TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: colors.ink,
                            disabledForegroundColor: colors.inactive,
                            backgroundColor: colors.mutedSurface,
                            minimumSize: Size(
                              0,
                              theme.layout.buttonHeight,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                theme.layout.buttonRadius,
                              ),
                            ),
                            textStyle: theme.typo.quizTitle.copyWith(
                              fontSize: 15,
                            ),
                          ),
                          onPressed: !weights
                              ? () => _remove(null)
                              : state.multipliers.any((v) => v != 1)
                              ? () => _adjust(List.filled(count, 1))
                              : null,
                          child: Text(weights ? '모두 ×1' : '전체 지우기'),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child:
                          widget.inlineAction ??
                          PrimaryButton(
                            label: '완료',
                            onPressed: () => Navigator.pop(context),
                          ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _input(List<String> entries) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    final wheel = widget.game == DrawGame.wheel;
    return SingleChildScrollView(
      controller: _inputScroll,
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: _focus,
                  autofocus:
                      widget.inlineAction == null &&
                      (!wheel || entries.isEmpty),
                  autocorrect: false,
                  enableSuggestions: false,
                  enableIMEPersonalizedLearning: false,
                  textInputAction: TextInputAction.done,
                  onEditingComplete: () {},
                  onSubmitted: (_) => _submit(),
                  cursorColor: colors.primary,
                  style: theme.typo.quizTitle.copyWith(
                    height: 1.5,
                    fontSize: 16,
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: colors.mutedSurface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    hintText:
                        '${wheel ? "항목" : "이름"} 입력 (${widget.game.maxLength}자 이내)',
                    hintMaxLines: 2,
                    hintStyle: theme.typo.quizSubtitle,
                  ),
                  onChanged: (_) {
                    if (_error != null) {
                      setState(() {
                        _error = null;
                      });
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  foregroundColor: colors.onPrimary,
                  backgroundColor: colors.primary,
                  textStyle: theme.typo.quizTitle.copyWith(
                    fontSize: 16,
                  ),
                  minimumSize: const Size(72, 54),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _submit,
                child: Text(_editing == null ? '입력' : '수정'),
              ),
            ],
          ),

          if (_error case final message?)
            Semantics(
              liveRegion: true,
              child: Text(
                message,
                style: theme.typo.quizSubtitle.copyWith(
                  color: colors.primary,
                ),
              ),
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final (i, name) in entries.indexed)
                InputChip(
                  label: Text(name),
                  labelStyle: theme.typo.quizTitle.copyWith(
                    fontSize: 15,
                  ),
                  backgroundColor: colors.mutedSurface,
                  selected: _editing == i,
                  selectedColor: colors.primary.withValues(
                    alpha: .12,
                  ),
                  showCheckmark: false,
                  side: BorderSide.none,
                  deleteIcon: Icon(
                    Icons.close_rounded,
                    size: 17,
                    color: colors.subtext,
                  ),
                  deleteButtonTooltipMessage: '$name 삭제',
                  onPressed: () => _edit(i, name),
                  onDeleted: () => _remove(i),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EditorTabs extends ConsumerWidget {
  const _EditorTabs({required this.weights, required this.onSelect});
  final bool weights;
  final ValueChanged<bool>? onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeServiceProvider);
    final colors = theme.color;
    Widget tab(String label, bool second) {
      final selected = weights == second;
      final enabled = !second || onSelect != null;
      return Expanded(
        child: Semantics(
          selected: selected,
          child: TextButton(
            onPressed: enabled ? () => onSelect?.call(second) : null,
            style: TextButton.styleFrom(
              foregroundColor: selected
                  ? colors.primary
                  : colors.subtext,
              disabledForegroundColor: colors.inactive,
              overlayColor: Colors.transparent,
              splashFactory: NoSplash.splashFactory,
              padding: EdgeInsets.zero,
              textStyle: theme.typo.subtitle2.copyWith(
                fontWeight: selected
                    ? theme.typo.semiBold
                    : FontWeight.normal,
              ),
            ),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: selected ? colors.primary : colors.divider,
                    width: selected ? 2.5 : 1,
                  ),
                ),
              ),
              child: Text(label),
            ),
          ),
        ),
      );
    }

    return Row(children: [tab('항목 입력', false), tab('비중·순서', true)]);
  }
}
