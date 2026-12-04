import 'package:flutter/material.dart';

import '../../services/choice_strategy.dart';
import '../../services/message_content_parser.dart';
import '../../theme/app_theme.dart';

class StoryChoicePanel extends StatefulWidget {
  const StoryChoicePanel({
    super.key,
    this.onRefresh,
    required this.choices,
    required this.onChoicesSelected,
    required this.onPreviewChoice,
    required this.onResetChoices,
  });

  final VoidCallback? onRefresh;
  final List<MessageChoice> choices;
  final ValueChanged<List<String>>? onChoicesSelected;
  final Future<void> Function(MessageChoice choice)? onPreviewChoice;
  final VoidCallback? onResetChoices;

  @override
  State<StoryChoicePanel> createState() => _StoryChoicePanelState();
}

class _StoryChoicePanelState extends State<StoryChoicePanel> {
  final Set<String> _selectedIndexes = <String>{};
  bool _expanded = true;

  bool get _enabled => widget.onChoicesSelected != null;

  @override
  Widget build(BuildContext context) {
    final lightPalette = AppTheme.isBasicPaletteMode || AppTheme.isFlowerMode;
    final themedDark = AppTheme.isEldritchMode || AppTheme.isTerminalMode;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: lightPalette
            ? AppTheme.activePrimary.withValues(alpha: 0.055)
            : themedDark
                ? AppTheme.activePalette.panelEnd.withValues(alpha: 0.78)
                : AppTheme.activePrimary.withValues(alpha: 0.075),
        borderRadius: BorderRadius.circular(
          AppTheme.isTerminalMode
              ? 6
              : AppTheme.isEldritchMode
                  ? 10
                  : 20,
        ),
        border: Border.all(
          color: AppTheme.activeLine.withValues(
            alpha: lightPalette
                ? 0.9
                : themedDark
                    ? 0.72
                    : 1,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '下一步选项',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppTheme.textMain,
                        fontWeight: FontWeight.w900,
                      ),
                ),
              ),
              if (widget.onRefresh != null)
                IconButton(
                    tooltip: '换一组选项',
                    icon: const Icon(Icons.refresh),
                    onPressed: widget.onRefresh),
              if (_selectedIndexes.isNotEmpty)
                TextButton.icon(
                  onPressed: _enabled ? _reset : null,
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: const Text('重置'),
                ),
              TextButton.icon(
                onPressed: () => setState(() => _expanded = !_expanded),
                icon: Icon(
                  _expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                ),
                label: Text(_expanded ? '收起' : '展开'),
              ),
            ],
          ),
          if (ChoiceStrategy.issues(widget.choices,
                  count: widget.choices.length == 3 ? 3 : 6)
              .isNotEmpty)
            const Text('这组选项不完整或有重复，可以换一组。'),
          if (_expanded) ...<Widget>[
            const SizedBox(height: 12),
            for (var index = 0;
                index < widget.choices.length;
                index++) ...<Widget>[
              _ChoiceButton(
                choice: widget.choices[index],
                selected:
                    _selectedIndexes.contains(widget.choices[index].index),
                onTap: !_enabled ? null : () => _toggle(widget.choices[index]),
                onPreview: widget.onPreviewChoice == null
                    ? null
                    : () => widget.onPreviewChoice!(widget.choices[index]),
              ),
              if (index != widget.choices.length - 1) const SizedBox(height: 9),
            ],
          ],
        ],
      ),
    );
  }

  void _toggle(MessageChoice choice) {
    setState(() {
      if (_selectedIndexes.contains(choice.index)) {
        _selectedIndexes.remove(choice.index);
      } else {
        _selectedIndexes.add(choice.index);
      }
    });
    widget.onChoicesSelected?.call(_selectedLabels());
  }

  void _reset() {
    setState(() => _selectedIndexes.clear());
    widget.onResetChoices?.call();
  }

  List<String> _selectedLabels() {
    return widget.choices
        .where((choice) => _selectedIndexes.contains(choice.index))
        .map((choice) => choice.label)
        .toList(growable: false);
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.choice,
    required this.selected,
    required this.onTap,
    required this.onPreview,
  });

  final MessageChoice choice;
  final bool selected;
  final VoidCallback? onTap;
  final Future<void> Function()? onPreview;

  @override
  Widget build(BuildContext context) {
    final lightPalette = AppTheme.isBasicPaletteMode || AppTheme.isFlowerMode;
    final themedDark = AppTheme.isEldritchMode || AppTheme.isTerminalMode;
    final titleColor = selected ? AppTheme.activePrimary : AppTheme.textMain;
    final bodyColor = selected ? AppTheme.textMain : AppTheme.textMuted;
    final iconColor = selected ? AppTheme.activePrimary : AppTheme.textWeak;
    final radius = AppTheme.isTerminalMode
        ? 6.0
        : AppTheme.isEldritchMode
            ? 10.0
            : 16.0;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: Ink(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                selected
                    ? AppTheme.activePrimary.withValues(
                        alpha: lightPalette
                            ? 0.16
                            : themedDark
                                ? 0.24
                                : 0.20,
                      )
                    : AppTheme.activePrimary.withValues(
                        alpha: lightPalette
                            ? 0.07
                            : themedDark
                                ? 0.10
                                : 0.08,
                      ),
                selected
                    ? AppTheme.activeSecondary.withValues(
                        alpha: lightPalette
                            ? 0.12
                            : themedDark
                                ? 0.18
                                : 0.16,
                      )
                    : AppTheme.activeSecondary.withValues(
                        alpha: lightPalette
                            ? 0.05
                            : themedDark
                                ? 0.08
                                : 0.06,
                      ),
              ],
            ),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: selected
                  ? AppTheme.activePrimary.withValues(alpha: 0.56)
                  : AppTheme.activeLine
                      .withValues(alpha: lightPalette ? 0.85 : 0.72),
            ),
            boxShadow: selected ? AppTheme.neonGlow(alpha: 0.05) : null,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? AppTheme.activePrimary.withValues(
                            alpha: lightPalette ? 0.18 : 0.24,
                          )
                        : AppTheme.activePrimary.withValues(
                            alpha: lightPalette ? 0.08 : 0.10,
                          ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    choice.index,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: titleColor,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    choice.label,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: bodyColor,
                          fontWeight:
                              lightPalette ? FontWeight.w700 : FontWeight.w500,
                          height: 1.5,
                        ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: AppTheme.glitchText('预演这个选项'),
                  onPressed: onPreview == null
                      ? null
                      : () async {
                          await onPreview!();
                        },
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.route_outlined,
                    color: iconColor,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.add_circle_outline_rounded,
                  color: iconColor,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
