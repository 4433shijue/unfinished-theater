import 'dart:math';

import 'package:flutter/material.dart';

import '../../models/bubble_style.dart';
import '../../theme/app_theme.dart';

class AssistantTextBubble extends StatelessWidget {
  const AssistantTextBubble({
    super.key,
    required this.child,
    required this.frameId,
    required this.stickerId,
    this.customStyle,
  });

  final Widget child;
  final String frameId;
  final String stickerId;
  final BubbleStyleSpec? customStyle;

  @override
  Widget build(BuildContext context) {
    final bubbleStyle = BubbleAppearance.forFrame(
      frameId,
      isUser: false,
      selected: false,
      customStyle: customStyle,
    );
    final bubbleFill = AppTheme.defaultAssistantBubbleGradient;
    return Stack(
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: bubbleStyle.gradient ?? bubbleFill,
            borderRadius: bubbleStyle.borderRadius,
            border: Border.all(
              color: bubbleStyle.borderColor,
              width: bubbleStyle.borderWidth,
            ),
            boxShadow: bubbleStyle.shadows,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: BubbleFrameArt(
                    frameId: frameId,
                    borderRadius: bubbleStyle.borderRadius,
                    accentColor: bubbleStyle.borderColor,
                    isUser: false,
                  ),
                ),
                if (customStyle?.decorationText?.isNotEmpty == true)
                  Positioned(
                    right: 4,
                    top: 0,
                    child: IgnorePointer(
                      child: Text(
                        customStyle!.decorationText!,
                        style: TextStyle(
                          color: (customStyle!.accentColor ??
                                  bubbleStyle.borderColor)
                              .withValues(
                            alpha: customStyle!.decorationOpacity ?? 0.24,
                          ),
                          fontSize: customStyle!.decorationSize ?? 30,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                child,
              ],
            ),
          ),
        ),
        CosmeticStickerBadge(
          stickerId: stickerId,
          alignment: Alignment.topLeft,
        ),
      ],
    );
  }
}

class BubbleFramePreview extends StatelessWidget {
  const BubbleFramePreview({
    super.key,
    required this.frameId,
    this.customStyle,
    this.isUser = false,
    this.label,
  });

  final String frameId;
  final BubbleStyleSpec? customStyle;
  final bool isUser;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final style = BubbleAppearance.forFrame(
      frameId,
      isUser: isUser,
      selected: false,
      customStyle: customStyle,
    );
    final textColor = customStyle?.textFor(isUser) ??
        (isUser ? Colors.white : AppTheme.assistantBubbleTextColor);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 72, maxWidth: 330),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: style.gradient ??
              (isUser
                  ? LinearGradient(
                      colors: <Color>[
                        AppTheme.activePrimary.withValues(alpha: 0.76),
                        AppTheme.activeSecondary.withValues(alpha: 0.54),
                      ],
                    )
                  : AppTheme.defaultAssistantBubbleGradient),
          borderRadius: style.borderRadius,
          border: Border.all(
            color: style.borderColor,
            width: style.borderWidth,
          ),
          boxShadow: style.shadows,
        ),
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: BubbleFrameArt(
                frameId: frameId,
                borderRadius: style.borderRadius,
                accentColor: style.borderColor,
                isUser: isUser,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 20, 14),
              child: Text(
                label ?? (isUser ? '我推开门，故事从这里继续。' : '灯光亮起，下一幕正等待你的选择。'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: textColor,
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BubbleFrameArt extends StatelessWidget {
  const BubbleFrameArt({
    super.key,
    required this.frameId,
    required this.borderRadius,
    required this.accentColor,
    required this.isUser,
  });

  static const String _assetRoot = 'assets/bubble_skins';

  final String frameId;
  final BorderRadius borderRadius;
  final Color accentColor;
  final bool isUser;

  @override
  Widget build(BuildContext context) {
    final usesPaper = switch (frameId) {
      'frame_sticky_note' ||
      'frame_moon_ticket' ||
      'frame_cream_note' ||
      'frame_film_strip' =>
        true,
      _ => false,
    };
    return IgnorePointer(
      child: ClipRRect(
        borderRadius: borderRadius,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (usesPaper)
              Opacity(
                opacity: isUser ? 0.08 : 0.13,
                child: Image.asset(
                  '$_assetRoot/paper-grain.png',
                  fit: BoxFit.cover,
                  repeat: ImageRepeat.repeat,
                  color: accentColor,
                  colorBlendMode: BlendMode.softLight,
                  filterQuality: FilterQuality.low,
                ),
              ),
            CustomPaint(
              painter: _BubbleFramePainter(
                frameId: frameId,
                color: accentColor,
              ),
            ),
            if (frameId == 'frame_sticky_note')
              Align(
                alignment: const Alignment(0, -1.10),
                child: _TintedBubbleAsset(
                  path: '$_assetRoot/ornament-tape.png',
                  color: accentColor,
                  width: 92,
                  height: 42,
                  opacity: 0.40,
                ),
              ),
            if (frameId == 'frame_cat_paw')
              Align(
                alignment: const Alignment(0.96, 0.92),
                child: _TintedBubbleAsset(
                  path: '$_assetRoot/ornament-paw.png',
                  color: accentColor,
                  width: 58,
                  height: 58,
                  opacity: 0.18,
                ),
              ),
            if (frameId == 'frame_moon_ticket')
              Align(
                alignment: const Alignment(0.96, -0.82),
                child: _TintedBubbleAsset(
                  path: '$_assetRoot/ornament-moon.png',
                  color: accentColor,
                  width: 54,
                  height: 54,
                  opacity: 0.20,
                ),
              ),
            if (frameId == 'frame_whisper_rift')
              Align(
                alignment: const Alignment(1.05, 0),
                child: _TintedBubbleAsset(
                  path: '$_assetRoot/ornament-rift.png',
                  color: accentColor,
                  width: 88,
                  height: 132,
                  opacity: 0.18,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TintedBubbleAsset extends StatelessWidget {
  const _TintedBubbleAsset({
    required this.path,
    required this.color,
    required this.width,
    required this.height,
    required this.opacity,
  });

  final String path;
  final Color color;
  final double width;
  final double height;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: ColorFiltered(
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
        child: Image.asset(
          path,
          width: width,
          height: height,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}

class _BubbleFramePainter extends CustomPainter {
  const _BubbleFramePainter({required this.frameId, required this.color});

  final String frameId;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final paint = Paint()
      ..color = color.withValues(alpha: 0.34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    switch (frameId) {
      case 'frame_sticky_note':
        final fold = Path()
          ..moveTo(size.width - 30, size.height)
          ..lineTo(size.width, size.height - 30)
          ..lineTo(size.width, size.height);
        canvas.drawPath(
          fold,
          Paint()
            ..color = color.withValues(alpha: 0.20)
            ..style = PaintingStyle.fill,
        );
        canvas.drawLine(
          Offset(size.width - 30, size.height),
          Offset(size.width, size.height - 30),
          paint,
        );
        break;
      case 'frame_moon_ticket':
      case 'frame_roulette_ticket_stub':
        _drawDashedLine(
          canvas,
          Offset(size.width - 44, 10),
          Offset(size.width - 44, size.height - 10),
          paint,
          dash: 5,
          gap: 5,
        );
        canvas.drawCircle(Offset(0, size.height * 0.5), 8, paint);
        canvas.drawCircle(Offset(size.width, size.height * 0.5), 8, paint);
        break;
      case 'frame_film_strip':
        final holePaint = Paint()
          ..color = color.withValues(alpha: 0.40)
          ..style = PaintingStyle.fill;
        for (double x = 12; x < size.width - 8; x += 22) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x, 5, 10, 4),
              const Radius.circular(1),
            ),
            holePaint,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x, size.height - 9, 10, 4),
              const Radius.circular(1),
            ),
            holePaint,
          );
        }
        break;
      case 'frame_pixel_quest':
        canvas.drawRect(
          Rect.fromLTWH(6, 6, size.width - 12, size.height - 12),
          paint..strokeWidth = 2,
        );
        final blockPaint = Paint()
          ..color = color.withValues(alpha: 0.55)
          ..style = PaintingStyle.fill;
        for (final offset in <Offset>[
          const Offset(4, 4),
          Offset(size.width - 10, 4),
          Offset(4, size.height - 10),
          Offset(size.width - 10, size.height - 10),
        ]) {
          canvas.drawRect(
              Rect.fromLTWH(offset.dx, offset.dy, 6, 6), blockPaint);
        }
        break;
      case 'frame_inbox_burst':
        final stripePaint = Paint()
          ..color = color.withValues(alpha: 0.34)
          ..strokeWidth = 2;
        for (double x = 8; x < size.width; x += 18) {
          canvas.drawLine(Offset(x, 2), Offset(x + 8, 8), stripePaint);
          canvas.drawLine(
            Offset(x, size.height - 2),
            Offset(x + 8, size.height - 8),
            stripePaint,
          );
        }
        break;
      case 'frame_cream_note':
        _drawDashedLine(
          canvas,
          const Offset(14, 9),
          Offset(size.width - 14, 9),
          paint,
          dash: 2,
          gap: 5,
        );
        break;
      case 'frame_bad_luck_charm':
      case 'frame_roulette_debt_stamp':
        final stampPaint = Paint()
          ..color = color.withValues(alpha: 0.24)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        canvas.save();
        canvas.translate(size.width - 36, 27);
        canvas.rotate(-0.24);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-24, -12, 48, 24),
            const Radius.circular(3),
          ),
          stampPaint,
        );
        canvas.drawLine(const Offset(-17, 0), const Offset(17, 0), stampPaint);
        canvas.restore();
        break;
      case 'frame_roulette_pity_ring':
        canvas.drawCircle(
          Offset(size.width - 24, size.height * 0.5),
          18,
          paint,
        );
        canvas.drawCircle(
          Offset(size.width - 24, size.height * 0.5),
          12,
          paint,
        );
        break;
      case 'frame_roulette_gold_scratch':
      case 'frame_roulette_static_luck':
        final scratchPaint = Paint()
          ..color = color.withValues(alpha: 0.28)
          ..strokeWidth = 1.4;
        for (double y = 12; y < size.height - 6; y += 13) {
          canvas.drawLine(
            Offset(size.width - 58, y),
            Offset(size.width - 16, y - 7),
            scratchPaint,
          );
        }
        break;
      default:
        break;
    }
  }

  void _drawDashedLine(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint, {
    required double dash,
    required double gap,
  }) {
    final delta = end - start;
    final distance = delta.distance;
    if (distance <= 0) {
      return;
    }
    final direction = delta / distance;
    for (double offset = 0; offset < distance; offset += dash + gap) {
      canvas.drawLine(
        start + direction * offset,
        start + direction * min(offset + dash, distance),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BubbleFramePainter oldDelegate) {
    return oldDelegate.frameId != frameId || oldDelegate.color != color;
  }
}

class BubbleAppearance {
  static List<Color> assistantBackgrounds(
          String frameId, BubbleStyleSpec? custom) =>
      (BubbleAppearance.forFrame(frameId,
                      isUser: false, selected: false, customStyle: custom)
                  .gradient ??
              AppTheme.defaultAssistantBubbleGradient)
          .colors;

  const BubbleAppearance({
    required this.borderRadius,
    required this.borderColor,
    required this.borderWidth,
    required this.shadows,
    this.gradient,
  });

  final BorderRadius borderRadius;
  final Color borderColor;
  final double borderWidth;
  final List<BoxShadow> shadows;
  final Gradient? gradient;

  factory BubbleAppearance.forFrame(
    String frameId, {
    required bool isUser,
    required bool selected,
    BubbleStyleSpec? customStyle,
  }) {
    final baseShadow = <BoxShadow>[
      BoxShadow(
        color: AppTheme.activePrimary.withValues(alpha: selected ? 0.13 : 0.07),
        blurRadius: selected ? 18 : 12,
        offset: const Offset(0, 8),
      ),
    ];
    if (customStyle != null) {
      final background = customStyle.backgroundFor(isUser) ??
          AppTheme.panel.withValues(alpha: 0.88);
      final borderColor = customStyle.borderFor(isUser) ?? AppTheme.activeLine;
      final shadowColor =
          customStyle.shadowColor ?? borderColor.withValues(alpha: 0.16);
      return BubbleAppearance(
        borderRadius: BorderRadius.circular(customStyle.borderRadius ?? 22),
        borderColor: selected ? AppTheme.activeSoft : borderColor,
        borderWidth: selected ? 2.4 : (customStyle.borderWidth ?? 2),
        shadows: <BoxShadow>[
          BoxShadow(
            color: shadowColor.withValues(alpha: selected ? 0.30 : 0.18),
            blurRadius: customStyle.shadowBlur ?? 18,
            offset: const Offset(0, 8),
          ),
        ],
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            background,
            Color.lerp(background, Colors.white, 0.18) ?? background,
          ],
        ),
      );
    }

    if (AppTheme.isBasicPaletteMode && !isUser) {
      return switch (frameId) {
        'frame_sticky_note' => BubbleAppearance(
            borderRadius: BorderRadius.circular(18),
            borderColor: AppTheme.activeAccent.withValues(alpha: 0.78),
            borderWidth: 2.4,
            shadows: baseShadow,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Colors.white.withValues(alpha: 0.76),
                AppTheme.activeAccent.withValues(alpha: 0.12),
              ],
            ),
          ),
        'frame_cat_paw' => BubbleAppearance(
            borderRadius: BorderRadius.circular(30),
            borderColor: AppTheme.activeSoft.withValues(alpha: 0.82),
            borderWidth: 2.6,
            shadows: baseShadow,
            gradient: AppTheme.defaultAssistantBubbleGradient,
          ),
        'frame_moon_ticket' => BubbleAppearance(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(12),
              topRight: Radius.circular(28),
              bottomLeft: Radius.circular(28),
              bottomRight: Radius.circular(12),
            ),
            borderColor: AppTheme.activeSecondary.withValues(alpha: 0.78),
            borderWidth: 2.2,
            shadows: baseShadow,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Colors.white.withValues(alpha: 0.76),
                AppTheme.activeSecondary.withValues(alpha: 0.12),
              ],
            ),
          ),
        'frame_whisper_rift' => BubbleAppearance(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(34),
              topRight: Radius.circular(8),
              bottomLeft: Radius.circular(10),
              bottomRight: Radius.circular(34),
            ),
            borderColor: AppTheme.activePrimary.withValues(alpha: 0.84),
            borderWidth: 2.8,
            shadows: baseShadow,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Colors.white.withValues(alpha: 0.72),
                AppTheme.activePrimary.withValues(alpha: 0.13),
              ],
            ),
          ),
        'frame_inbox_burst' => BubbleAppearance(
            borderRadius: BorderRadius.circular(16),
            borderColor: AppTheme.activeAccent.withValues(alpha: 0.86),
            borderWidth: 2.5,
            shadows: baseShadow,
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: <Color>[
                AppTheme.activeAccent.withValues(alpha: 0.13),
                Colors.white.withValues(alpha: 0.74),
              ],
            ),
          ),
        'frame_cream_note' => BubbleAppearance(
            borderRadius: BorderRadius.circular(26),
            borderColor: const Color(0xFFD6A967).withValues(alpha: 0.70),
            borderWidth: 2.4,
            shadows: baseShadow,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                const Color(0xFFFFF3DB).withValues(alpha: 0.64),
                Colors.white.withValues(alpha: 0.72),
              ],
            ),
          ),
        'frame_film_strip' => BubbleAppearance(
            borderRadius: BorderRadius.circular(10),
            borderColor: const Color(0xFFC5A76C).withValues(alpha: 0.74),
            borderWidth: 3,
            shadows: baseShadow,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Colors.white.withValues(alpha: 0.72),
                const Color(0xFFD8C08E).withValues(alpha: 0.12),
              ],
            ),
          ),
        'frame_pixel_quest' => BubbleAppearance(
            borderRadius: BorderRadius.circular(6),
            borderColor: AppTheme.activeSoft.withValues(alpha: 0.86),
            borderWidth: 3.2,
            shadows: baseShadow,
            gradient: AppTheme.defaultAssistantBubbleGradient,
          ),
        'frame_bad_luck_charm' => BubbleAppearance(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(6),
              topRight: Radius.circular(26),
              bottomLeft: Radius.circular(26),
              bottomRight: Radius.circular(6),
            ),
            borderColor: const Color(0xFFB85B5B).withValues(alpha: 0.70),
            borderWidth: 2.7,
            shadows: baseShadow,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Colors.white.withValues(alpha: 0.74),
                const Color(0xFFFF6B6B).withValues(alpha: 0.10),
              ],
            ),
          ),
        _ => BubbleAppearance(
            borderRadius: BorderRadius.circular(22),
            borderColor: selected
                ? AppTheme.activeSoft.withValues(alpha: 0.48)
                : AppTheme.activeLine.withValues(alpha: 0.72),
            borderWidth: 1,
            shadows: baseShadow,
            gradient: AppTheme.defaultAssistantBubbleGradient,
          ),
      };
    }

    if (AppTheme.isFlowerMode ||
        AppTheme.isMechanicalMode ||
        AppTheme.isRainRadioMode ||
        AppTheme.isEldritchMode ||
        AppTheme.isTerminalMode ||
        AppTheme.isPastureMode ||
        AppTheme.isVinylMode) {
      final accent = AppTheme.isFlowerMode
          ? const Color(0xFFA67A7B)
          : AppTheme.isMechanicalMode
              ? const Color(0xFFD8AD62)
              : AppTheme.isRainRadioMode
                  ? const Color(0xFFD7EBF2)
                  : AppTheme.isEldritchMode
                      ? const Color(0xFF9D3832)
                      : AppTheme.isTerminalMode
                          ? const Color(0xFF00D5FF)
                          : AppTheme.isPastureMode
                              ? const Color(0xFF6FAFCD)
                              : const Color(0xFFE0B56F);
      final ink = AppTheme.isFlowerMode
          ? const Color(0xFF7B605E)
          : AppTheme.isMechanicalMode
              ? const Color(0xFFB77B35)
              : AppTheme.isRainRadioMode
                  ? const Color(0xFF9BBDCA)
                  : AppTheme.isEldritchMode
                      ? const Color(0xFFCE8F69)
                      : AppTheme.isTerminalMode
                          ? const Color(0xFFC4CCD6)
                          : AppTheme.isPastureMode
                              ? const Color(0xFF91C58E)
                              : const Color(0xFFFFD796);
      final radius = switch (frameId) {
        'frame_film_strip' => BorderRadius.circular(12),
        'frame_pixel_quest' => BorderRadius.circular(8),
        'frame_bad_luck_charm' => BorderRadius.circular(26),
        'frame_whisper_rift' => const BorderRadius.only(
            topLeft: Radius.circular(34),
            topRight: Radius.circular(8),
            bottomLeft: Radius.circular(10),
            bottomRight: Radius.circular(34),
          ),
        'frame_moon_ticket' => const BorderRadius.only(
            topLeft: Radius.circular(12),
            topRight: Radius.circular(28),
            bottomLeft: Radius.circular(28),
            bottomRight: Radius.circular(12),
          ),
        'frame_inbox_burst' => BorderRadius.circular(16),
        'frame_cat_paw' => BorderRadius.circular(30),
        'frame_cream_note' => BorderRadius.circular(26),
        'frame_sticky_note' => BorderRadius.circular(18),
        _ => BorderRadius.circular(22),
      };
      final frameBoost = frameId == 'frame_default' ? 0.0 : 0.24;
      final frameAccent = switch (frameId) {
        'frame_sticky_note' => AppTheme.activeAccent,
        'frame_cat_paw' => AppTheme.activeSoft,
        'frame_moon_ticket' => AppTheme.activeSecondary,
        'frame_whisper_rift' => AppTheme.activePrimary,
        'frame_inbox_burst' => AppTheme.activeAccent,
        'frame_cream_note' => const Color(0xFFD6A967),
        'frame_film_strip' => const Color(0xFFD8C08E),
        'frame_pixel_quest' => AppTheme.activeSoft,
        'frame_bad_luck_charm' => const Color(0xFFFF6B6B),
        _ => ink,
      };
      final assistantGradient = AppTheme.isFlowerMode
          ? LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                const Color(0xFFFFFCF6).withValues(alpha: 0.94),
                const Color(0xFFF1E7DD).withValues(alpha: 0.88),
              ],
            )
          : AppTheme.isMechanicalMode
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    const Color(0xFF2D2217).withValues(alpha: 0.92),
                    const Color(0xFF17110C).withValues(alpha: 0.86),
                  ],
                )
              : AppTheme.isEldritchMode
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        const Color(0xFF1B0607).withValues(alpha: 0.94),
                        const Color(0xFF050000).withValues(alpha: 0.86),
                        const Color(0xFF9D3832).withValues(alpha: 0.12),
                      ],
                    )
                  : AppTheme.isTerminalMode
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: <Color>[
                            const Color(0xFF1C1F24).withValues(alpha: 0.92),
                            const Color(0xFF050607).withValues(alpha: 0.78),
                            const Color(0xFF00D5FF).withValues(alpha: 0.10),
                          ],
                        )
                      : AppTheme.isPastureMode
                          ? LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: <Color>[
                                Colors.white.withValues(alpha: 0.90),
                                const Color(0xFFE8F8FF).withValues(alpha: 0.78),
                                const Color(0xFFF6EFC8).withValues(alpha: 0.45),
                              ],
                            )
                          : AppTheme.isVinylMode
                              ? AppTheme.defaultAssistantBubbleGradient
                              : LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: <Color>[
                                    const Color(0xFF173245)
                                        .withValues(alpha: 0.82),
                                    const Color(0xFF0D1B27)
                                        .withValues(alpha: 0.76),
                                  ],
                                );
      final userGradient = AppTheme.isFlowerMode
          ? LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                const Color(0xFFA67A7B).withValues(alpha: 0.82),
                const Color(0xFFC1ADA8).withValues(alpha: 0.78),
              ],
            )
          : AppTheme.isMechanicalMode
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    const Color(0xFFB77B35).withValues(alpha: 0.84),
                    const Color(0xFF6F4329).withValues(alpha: 0.78),
                  ],
                )
              : AppTheme.isEldritchMode
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        const Color(0xFF9D3832).withValues(alpha: 0.52),
                        const Color(0xFFCE8F69).withValues(alpha: 0.22),
                        const Color(0xFF050000).withValues(alpha: 0.54),
                      ],
                    )
                  : AppTheme.isTerminalMode
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: <Color>[
                            const Color(0xFFC4CCD6).withValues(alpha: 0.24),
                            const Color(0xFF00D5FF).withValues(alpha: 0.16),
                            const Color(0xFF050607).withValues(alpha: 0.58),
                          ],
                        )
                      : AppTheme.isPastureMode
                          ? LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: <Color>[
                                const Color(0xFF9CD2E8).withValues(alpha: 0.62),
                                const Color(0xFFF1D783).withValues(alpha: 0.54),
                              ],
                            )
                          : AppTheme.isVinylMode
                              ? LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: <Color>[
                                    const Color(0xFFE0B56F)
                                        .withValues(alpha: 0.74),
                                    const Color(0xFF9B6038)
                                        .withValues(alpha: 0.78),
                                  ],
                                )
                              : LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: <Color>[
                                    const Color(0xFF9BBDCA)
                                        .withValues(alpha: 0.72),
                                    const Color(0xFF4E768B)
                                        .withValues(alpha: 0.76),
                                  ],
                                );
      return BubbleAppearance(
        borderRadius: radius,
        borderColor: selected
            ? accent.withValues(alpha: 0.90)
            : frameAccent.withValues(alpha: 0.55 + frameBoost),
        borderWidth: frameId == 'frame_default'
            ? 1.2
            : frameId == 'frame_pixel_quest'
                ? 3.2
                : frameId == 'frame_film_strip'
                    ? 3.0
                    : 2.4,
        shadows: <BoxShadow>[
          BoxShadow(
            color: accent.withValues(alpha: selected ? 0.16 : 0.07),
            blurRadius: selected ? 16 : 10,
            offset: const Offset(0, 6),
          ),
          if (frameId != 'frame_default')
            BoxShadow(
              color: frameAccent.withValues(alpha: 0.12),
              blurRadius: frameId == 'frame_pixel_quest' ? 0 : 18,
              offset: frameId == 'frame_pixel_quest'
                  ? const Offset(5, 5)
                  : Offset.zero,
            ),
        ],
        gradient: isUser ? userGradient : assistantGradient,
      );
    }

    return switch (frameId) {
      'frame_sticky_note' => BubbleAppearance(
          borderRadius: BorderRadius.circular(18),
          borderColor: AppTheme.activeAccent.withValues(alpha: 0.88),
          borderWidth: 2.4,
          shadows: <BoxShadow>[
            ...baseShadow,
            BoxShadow(
              color: AppTheme.activeAccent.withValues(alpha: 0.08),
              blurRadius: 18,
            ),
          ],
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              AppTheme.activeAccent.withValues(alpha: isUser ? 0.30 : 0.16),
              AppTheme.activePalette.panelEnd.withValues(alpha: 0.88),
            ],
          ),
        ),
      'frame_cat_paw' => BubbleAppearance(
          borderRadius: BorderRadius.circular(30),
          borderColor: AppTheme.activeSoft.withValues(alpha: 0.92),
          borderWidth: 2.6,
          shadows: <BoxShadow>[
            ...baseShadow,
            BoxShadow(
              color: AppTheme.activeSoft.withValues(alpha: 0.10),
              blurRadius: 24,
            ),
          ],
        ),
      'frame_moon_ticket' => BubbleAppearance(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(12),
            topRight: Radius.circular(28),
            bottomLeft: Radius.circular(28),
            bottomRight: Radius.circular(12),
          ),
          borderColor: AppTheme.activeSecondary.withValues(alpha: 0.86),
          borderWidth: 2.2,
          shadows: <BoxShadow>[
            ...baseShadow,
            BoxShadow(
              color: AppTheme.activeSecondary.withValues(alpha: 0.13),
              blurRadius: 22,
            ),
          ],
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              AppTheme.activePalette.panelStart.withValues(alpha: 0.94),
              AppTheme.activeSecondary.withValues(alpha: isUser ? 0.26 : 0.12),
            ],
          ),
        ),
      'frame_whisper_rift' => BubbleAppearance(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(34),
            topRight: Radius.circular(8),
            bottomLeft: Radius.circular(10),
            bottomRight: Radius.circular(34),
          ),
          borderColor: AppTheme.activePrimary.withValues(alpha: 0.95),
          borderWidth: 2.8,
          shadows: <BoxShadow>[
            ...baseShadow,
            BoxShadow(
              color: AppTheme.activePrimary.withValues(alpha: 0.22),
              blurRadius: 28,
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.30),
              blurRadius: 18,
              offset: const Offset(0, 12),
            ),
          ],
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              AppTheme.activePalette.panelStart.withValues(alpha: 0.96),
              AppTheme.activePrimary.withValues(alpha: isUser ? 0.22 : 0.12),
              Colors.black.withValues(alpha: 0.12),
            ],
          ),
        ),
      'frame_inbox_burst' => BubbleAppearance(
          borderRadius: BorderRadius.circular(16),
          borderColor: AppTheme.activeAccent.withValues(alpha: 0.96),
          borderWidth: 2.5,
          shadows: <BoxShadow>[
            ...baseShadow,
            BoxShadow(
              color: AppTheme.activeAccent.withValues(alpha: 0.18),
              blurRadius: 26,
            ),
          ],
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: <Color>[
              AppTheme.activeAccent.withValues(alpha: isUser ? 0.24 : 0.14),
              AppTheme.activePalette.panelEnd.withValues(alpha: 0.94),
            ],
          ),
        ),
      'frame_cream_note' => BubbleAppearance(
          borderRadius: BorderRadius.circular(26),
          borderColor: const Color(0xFFFFD8A8).withValues(alpha: 0.94),
          borderWidth: 2.4,
          shadows: <BoxShadow>[
            ...baseShadow,
            BoxShadow(
              color: const Color(0xFFFFD8A8).withValues(alpha: 0.16),
              blurRadius: 22,
            ),
          ],
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              const Color(0xFFFFE9C9).withValues(alpha: isUser ? 0.26 : 0.15),
              AppTheme.activePalette.panelEnd.withValues(alpha: 0.92),
            ],
          ),
        ),
      'frame_film_strip' => BubbleAppearance(
          borderRadius: BorderRadius.circular(10),
          borderColor: const Color(0xFFD8C08E).withValues(alpha: 0.9),
          borderWidth: 3,
          shadows: <BoxShadow>[
            ...baseShadow,
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.34),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Colors.black.withValues(alpha: 0.16),
              AppTheme.activePalette.panelStart.withValues(alpha: 0.94),
              const Color(0xFFD8C08E).withValues(alpha: isUser ? 0.18 : 0.08),
            ],
          ),
        ),
      'frame_pixel_quest' => BubbleAppearance(
          borderRadius: BorderRadius.circular(6),
          borderColor: AppTheme.activeSoft.withValues(alpha: 0.98),
          borderWidth: 3.2,
          shadows: <BoxShadow>[
            ...baseShadow,
            BoxShadow(
              color: AppTheme.activeSoft.withValues(alpha: 0.18),
              blurRadius: 0,
              offset: const Offset(5, 5),
            ),
          ],
        ),
      'frame_bad_luck_charm' => BubbleAppearance(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(6),
            topRight: Radius.circular(26),
            bottomLeft: Radius.circular(26),
            bottomRight: Radius.circular(6),
          ),
          borderColor: const Color(0xFFFF6B6B).withValues(alpha: 0.9),
          borderWidth: 2.7,
          shadows: <BoxShadow>[
            ...baseShadow,
            BoxShadow(
              color: const Color(0xFFFF6B6B).withValues(alpha: 0.18),
              blurRadius: 26,
            ),
          ],
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              const Color(0xFFFF6B6B).withValues(alpha: isUser ? 0.22 : 0.11),
              AppTheme.activePalette.panelEnd.withValues(alpha: 0.94),
            ],
          ),
        ),
      _ => BubbleAppearance(
          borderRadius: BorderRadius.circular(22),
          borderColor: selected
              ? AppTheme.activeSoft.withValues(alpha: 0.48)
              : AppTheme.activeLine.withValues(alpha: isUser ? 0.35 : 0.85),
          borderWidth: 1,
          shadows: baseShadow,
        ),
    };
  }
}

class CosmeticStickerBadge extends StatelessWidget {
  const CosmeticStickerBadge({
    super.key,
    required this.stickerId,
    required this.alignment,
  });

  final String stickerId;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final glyph = switch (stickerId) {
      'sticker_duck' => '鸭',
      'sticker_crown' => '冠',
      'sticker_ghost' => '幽',
      _ => '',
    };
    if (glyph.isEmpty) {
      return const SizedBox.shrink();
    }

    return Positioned.fill(
      child: IgnorePointer(
        child: Align(
          alignment: alignment,
          child: Transform.translate(
            offset:
                alignment.x > 0 ? const Offset(8, -8) : const Offset(-8, -8),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: AppTheme.actionGradient,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.34),
                ),
                boxShadow: AppTheme.neonGlow(alpha: 0.10),
              ),
              alignment: Alignment.center,
              child: Text(
                glyph,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
