import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/auth/bloc/auth_bloc.dart';
import '../../features/auth/bloc/auth_state.dart';

class AsmitaCoachMarkStep {
  final GlobalKey targetKey;
  final String title;
  final String description;
  final bool isCircle;

  const AsmitaCoachMarkStep({
    required this.targetKey,
    required this.title,
    required this.description,
    this.isCircle = false,
  });
}

class AsmitaCoachMark {
  /// Temporary testing flag: when true, all tours always show even if already seen.
  static const bool forceShowAllForTesting = true;
  static bool _isShowing = false;

  static bool get isShowing => _isShowing;

  static Future<void> showIfFirstTime(
    BuildContext context, {
    required String storageKey,
    Object? userId,
    required List<AsmitaCoachMarkStep> steps,
  }) async {
    if (steps.isEmpty) return;
    Object? resolvedUserId = userId;
    if (resolvedUserId == null) {
      try {
        final authState = context.read<AuthBloc>().state;
        if (authState is AuthAuthenticated) {
          resolvedUserId = authState.user.userId;
        }
      } catch (_) {}
    }
    final effectiveKey =
        resolvedUserId != null ? '${storageKey}_u$resolvedUserId' : storageKey;
    if (!context.mounted) return;
    if (!TickerMode.of(context)) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    if (!forceShowAllForTesting) {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(effectiveKey) == true) return;
      await prefs.setBool(effectiveKey, true);
    }
    if (!context.mounted) return;
    await show(context, steps: steps);
  }

  static Future<void> show(
    BuildContext context, {
    required List<AsmitaCoachMarkStep> steps,
  }) async {
    if (steps.isEmpty || _isShowing) return;
    _isShowing = true;
    try {
      await showGeneralDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierLabel: 'CoachMark',
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (ctx, _, _) => _CoachMarkOverlay(steps: steps),
      );
    } finally {
      _isShowing = false;
    }
  }
}

class _CoachMarkOverlay extends StatefulWidget {
  final List<AsmitaCoachMarkStep> steps;

  const _CoachMarkOverlay({required this.steps});

  @override
  State<_CoachMarkOverlay> createState() => _CoachMarkOverlayState();
}

class _CoachMarkOverlayState extends State<_CoachMarkOverlay> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ensureValidStep();
    });
  }

  void _ensureValidStep() {
    while (_index < widget.steps.length && _targetRect(widget.steps[_index]) == null) {
      _index++;
    }
    if (_index >= widget.steps.length) {
      Navigator.of(context).pop();
    } else if (mounted) {
      setState(() {});
    }
  }

  Rect? _targetRect(AsmitaCoachMarkStep step) {
    final ctx = step.targetKey.currentContext;
    if (ctx == null || !ctx.mounted) return null;
    final renderObj = ctx.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.hasSize) return null;
    final offset = renderObj.localToGlobal(Offset.zero);
    return (offset & renderObj.size).inflate(8);
  }

  void _next() async {
    int nextIdx = _index + 1;
    while (nextIdx < widget.steps.length && _targetRect(widget.steps[nextIdx]) == null) {
      nextIdx++;
    }
    if (nextIdx < widget.steps.length) {
      final ctx = widget.steps[nextIdx].targetKey.currentContext;
      if (ctx != null) {
        await Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 220),
          alignment: 0.3,
        );
      }
      if (mounted) setState(() => _index = nextIdx);
    } else {
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final screen = mq.size;
    final safeTop = mq.padding.top + 12;
    final safeBottom = mq.padding.bottom + 12;
    final step = widget.steps[_index];
    final targetRect = _targetRect(step);
    final isLast = _index == widget.steps.length - 1;

    // Place the tooltip on whichever side of the target has more vertical room
    final spaceBelow =
        targetRect != null ? (screen.height - safeBottom - targetRect.bottom) : 0.0;
    final spaceAbove =
        targetRect != null ? (targetRect.top - safeTop) : 0.0;
    final placeBelow =
        targetRect == null || spaceBelow >= 230 || spaceBelow >= spaceAbove;

    const double arrowGap = 38.0;
    final arrowFromY = targetRect == null
        ? 0.0
        : (placeBelow
            ? (targetRect.bottom + arrowGap - 4).clamp(safeTop, screen.height - safeBottom)
            : (targetRect.top - arrowGap + 4).clamp(safeTop, screen.height - safeBottom));
    final arrowToY = targetRect == null
        ? 0.0
        : (placeBelow
            ? (targetRect.bottom + 8).clamp(safeTop, screen.height - safeBottom)
            : (targetRect.top - 8).clamp(safeTop, screen.height - safeBottom));

    final tooltipContent = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: screen.width - 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            step.title,
            textAlign: TextAlign.center,
            style: GoogleFonts.montserrat(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            step.description,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 13.5,
              color: Colors.white.withValues(alpha: 0.92),
              height: 1.38,
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: _next,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF0F2E22),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 11),
              shape: const StadiumBorder(),
            ),
            child: Text(
              isLast ? 'Got It' : 'Next (${_index + 1}/${widget.steps.length})',
              style: GoogleFonts.montserrat(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (!isLast) ...[
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Skip tour',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: Colors.white70,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          // Dimmed scrim with spotlight cutout
          Positioned.fill(
            child: CustomPaint(
              painter: _SpotlightPainter(
                targetRect: targetRect,
                isCircle: step.isCircle,
              ),
            ),
          ),

          // Curved arrow pointing from text block to target
          if (targetRect != null)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _CurvedArrowPainter(
                    from: Offset(screen.width * 0.5, arrowFromY),
                    to: Offset(
                      targetRect.center.dx.clamp(24.0, screen.width - 24.0),
                      arrowToY,
                    ),
                  ),
                ),
              ),
            ),

          // Tooltip content constrained strictly within safe bounds and scaled if tight
          if (targetRect == null)
            Positioned(
              left: 24,
              right: 24,
              top: safeTop,
              bottom: safeBottom,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: tooltipContent,
                ),
              ),
            )
          else if (placeBelow)
            Positioned(
              left: 24,
              right: 24,
              top: (targetRect.bottom + arrowGap).clamp(safeTop, screen.height - safeBottom - 80),
              bottom: safeBottom,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topCenter,
                child: tooltipContent,
              ),
            )
          else
            Positioned(
              left: 24,
              right: 24,
              top: safeTop,
              bottom: (screen.height - targetRect.top + arrowGap).clamp(safeBottom, screen.height - safeTop - 80),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomCenter,
                child: tooltipContent,
              ),
            ),
        ],
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Rect? targetRect;
  final bool isCircle;

  _SpotlightPainter({required this.targetRect, required this.isCircle});

  @override
  void paint(Canvas canvas, Size size) {
    final fullScreen = Path()..addRect(Offset.zero & size);
    Path finalPath = fullScreen;

    if (targetRect != null) {
      final cutout = Path();
      if (isCircle) {
        final radius = math.max(targetRect!.width, targetRect!.height) / 2;
        cutout.addOval(Rect.fromCircle(center: targetRect!.center, radius: radius));
      } else {
        cutout.addRRect(RRect.fromRectAndRadius(targetRect!, const Radius.circular(16)));
      }
      finalPath = Path.combine(PathOperation.difference, fullScreen, cutout);
    }

    canvas.drawPath(
      finalPath,
      Paint()..color = Colors.black.withValues(alpha: 0.78),
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) =>
      oldDelegate.targetRect != targetRect || oldDelegate.isCircle != isCircle;
}

class _CurvedArrowPainter extends CustomPainter {
  final Offset from;
  final Offset to;

  _CurvedArrowPainter({required this.from, required this.to});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    final dy = (to.dy - from.dy).abs();
    final curveOffset = (dy * 0.25).clamp(0.0, 28.0);
    final control = Offset(
      (from.dx + to.dx) / 2 + (to.dx >= from.dx ? -curveOffset : curveOffset),
      (from.dy + to.dy) / 2,
    );

    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(control.dx, control.dy, to.dx, to.dy);

    canvas.drawPath(path, paint);

    // Arrowhead at `to`
    final angle = math.atan2(to.dy - control.dy, to.dx - control.dx);
    const arrowLen = 12.0;
    const arrowAngle = 0.55;

    final p1 = Offset(
      to.dx - arrowLen * math.cos(angle - arrowAngle),
      to.dy - arrowLen * math.sin(angle - arrowAngle),
    );
    final p2 = Offset(
      to.dx - arrowLen * math.cos(angle + arrowAngle),
      to.dy - arrowLen * math.sin(angle + arrowAngle),
    );

    final head = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(to.dx, to.dy)
      ..lineTo(p2.dx, p2.dy);

    canvas.drawPath(head, paint);
  }

  @override
  bool shouldRepaint(covariant _CurvedArrowPainter oldDelegate) =>
      oldDelegate.from != from || oldDelegate.to != to;
}
