// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/bhagavatam_schedule.dart';

/// Rightmost vertical scrolling timeline ruler segment paired with a single
/// Adhyayam card. Adjacent contiguous rows connect flush edge-to-edge to form
/// a continuous physical ruler scale from `6 AM` through `12 PM`.
class TimelineRulerRail extends StatelessWidget {
  final String entryId;
  final TimelineRulerSlot slot;
  final bool connectTop;
  final bool connectBottom;
  final bool showBandFallback;
  final double bottomCardGap;

  const TimelineRulerRail({
    super.key,
    required this.entryId,
    required this.slot,
    this.connectTop = false,
    this.connectBottom = false,
    this.showBandFallback = false,
    this.bottomCardGap = 10.0,
  });

  static double railWidthFor(double screenWidth) =>
      screenWidth < 420 ? 48.0 : 58.0;

  static double railGapFor(double screenWidth) =>
      screenWidth < 420 ? 6.0 : 8.0;

  @override
  Widget build(BuildContext context) {
    final centerLabel =
        (slot.startLabel == null && slot.milestoneLabel == null)
            ? (slot.midHourLabel ??
                (showBandFallback ? slot.compactBandLabel : null))
            : null;

    final tooltipMessage = slot.milestoneLabel != null
        ? 'Target ${slot.milestoneLabel} (${slot.hourBandLabel})'
        : 'Timeline: ${slot.hourBandLabel}';

    final borderRadius = BorderRadius.vertical(
      top: connectTop ? Radius.zero : const Radius.circular(10),
      bottom: connectBottom ? Radius.zero : const Radius.circular(10),
    );

    return Tooltip(
      message: tooltipMessage,
      child: ClipRRect(
        key: ValueKey('timeline_ruler_$entryId'),
        borderRadius: borderRadius,
        child: ColoredBox(
          color: Colors.white.withValues(alpha: 0.90),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: _RulerGraduationPainter(
                  bottomCardGap: bottomCardGap,
                  connectTop: connectTop,
                  connectBottom: connectBottom,
                  hasStartLabel: slot.startLabel != null,
                  hasMilestoneLabel: slot.milestoneLabel != null,
                  hasCenterLabel: centerLabel != null,
                ),
              ),
              if (slot.startLabel != null)
                Positioned(
                  top: 3,
                  left: 4,
                  right: 3,
                  child: Container(
                    key: ValueKey('ruler_start_$entryId'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.teal.shade50,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.teal.shade500),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        slot.startLabel!,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.teal.shade900,
                        ),
                      ),
                    ),
                  ),
                ),
              if (centerLabel != null)
                Positioned(
                  top: 0,
                  bottom: bottomCardGap,
                  left: 10,
                  right: 3,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        centerLabel,
                        key: ValueKey('ruler_mid_$entryId'),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.teal.shade800,
                        ),
                      ),
                    ),
                  ),
                ),
              if (slot.milestoneLabel != null)
                Positioned(
                  bottom: bottomCardGap + 2,
                  left: 3,
                  right: 3,
                  child: Container(
                    key: ValueKey('ruler_milestone_$entryId'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 3,
                    ),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.teal.shade700,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        slot.milestoneLabel!,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RulerGraduationPainter extends CustomPainter {
  final double bottomCardGap;
  final bool connectTop;
  final bool connectBottom;
  final bool hasStartLabel;
  final bool hasMilestoneLabel;
  final bool hasCenterLabel;

  const _RulerGraduationPainter({
    required this.bottomCardGap,
    required this.connectTop,
    required this.connectBottom,
    required this.hasStartLabel,
    required this.hasMilestoneLabel,
    required this.hasCenterLabel,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cardHeight = (size.height - bottomCardGap).clamp(16.0, size.height);

    // Ruler spine (left) and subtle right/top/bottom edges
    final spinePaint = Paint()
      ..color = Colors.teal.shade400
      ..strokeWidth = 1.5;
    final edgePaint = Paint()
      ..color = Colors.teal.shade200
      ..strokeWidth = 1.0;

    canvas.drawLine(
      const Offset(0.75, 0),
      Offset(0.75, size.height),
      spinePaint,
    );
    canvas.drawLine(
      Offset(size.width - 0.5, 0),
      Offset(size.width - 0.5, size.height),
      edgePaint,
    );
    if (!connectTop) {
      canvas.drawLine(
        const Offset(0, 0.5),
        Offset(size.width, 0.5),
        edgePaint,
      );
    }
    if (!connectBottom) {
      canvas.drawLine(
        Offset(0, size.height - 0.5),
        Offset(size.width, size.height - 0.5),
        edgePaint,
      );
    }

    final minorPaint = Paint()
      ..color = Colors.teal.shade300
      ..strokeWidth = 1.1;
    final majorPaint = Paint()
      ..color = Colors.teal.shade700
      ..strokeWidth = 2.0;
    final mediumPaint = Paint()
      ..color = Colors.teal.shade700
      ..strokeWidth = 1.8;

    for (final fraction in const [0.2, 0.4, 0.6, 0.8]) {
      final y = cardHeight * fraction;
      canvas.drawLine(Offset(1.5, y), Offset(7.5, y), minorPaint);
    }

    if (connectBottom && bottomCardGap > 0) {
      final gapY = (cardHeight + bottomCardGap * 0.5).clamp(0.0, size.height);
      canvas.drawLine(Offset(1.5, gapY), Offset(7.5, gapY), minorPaint);
    }

    if (hasCenterLabel) {
      final midY = cardHeight * 0.5;
      canvas.drawLine(Offset(1.5, midY), Offset(11.0, midY), mediumPaint);
    }

    if (hasStartLabel) {
      const startY = 13.0;
      canvas.drawLine(
        const Offset(1.5, startY),
        const Offset(12.5, startY),
        majorPaint,
      );
    }

    if (hasMilestoneLabel) {
      final milestoneY = (cardHeight - 13.0).clamp(13.0, cardHeight);
      canvas.drawLine(
        Offset(1.5, milestoneY),
        Offset(size.width * 0.5, milestoneY),
        majorPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RulerGraduationPainter oldDelegate) {
    return bottomCardGap != oldDelegate.bottomCardGap ||
        connectTop != oldDelegate.connectTop ||
        connectBottom != oldDelegate.connectBottom ||
        hasStartLabel != oldDelegate.hasStartLabel ||
        hasMilestoneLabel != oldDelegate.hasMilestoneLabel ||
        hasCenterLabel != oldDelegate.hasCenterLabel;
  }
}
