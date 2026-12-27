import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/portfolio_provider.dart';

// Fintech Material 3 palette for the Welcome / Login experience.
const _kPrimary = Color(0xFF0E9F6E);
const _kPrimaryDark = Color(0xFF0B7A54);
const _kAccent = Color(0xFF10B981);
const _kBackground = Color(0xFFF8FAFC);
const _kSurface = Color(0xFFFFFFFF);
const _kTextPrimary = Color(0xFF0F172A);
const _kTextSecondary = Color(0xFF475569);
const _kTextMuted = Color(0xFF64748B);
const _kBorder = Color(0xFFE2E8F0);
const _kSoftEmerald = Color(0xFFE6F7F1);
const _kSoftEmeraldBorder = Color(0xFFBAE8D7);

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(portfolioProvider);
    final notifier = ref.read(portfolioProvider.notifier);

    final welcomeTheme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: _kBackground,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _kPrimary,
        brightness: Brightness.light,
        primary: _kPrimary,
        secondary: _kAccent,
        surface: _kSurface,
        onSurface: _kTextPrimary,
        onSurfaceVariant: _kTextSecondary,
        outlineVariant: _kBorder,
      ),
    );

    return Theme(
      data: welcomeTheme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: Scaffold(
          backgroundColor: _kBackground,
          body: Stack(
            children: [
              // Subtle ambient emerald wash behind the top hero area (fades to 0 inside bounds).
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: _TopAmbientGlow(),
                ),
              ),
              SafeArea(
                bottom: false,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 600;
                    final isShort = constraints.maxHeight < 680;
                    final viewBottomPadding =
                        MediaQuery.paddingOf(context).bottom;
                    final topPadding = isShort ? 16.0 : (isWide ? 32.0 : 32.0);
                    final waveHeight = math.max(
                      isShort ? 56.0 : 96.0,
                      (isShort ? 56.0 : 96.0) + viewBottomPadding * 0.4,
                    );

                    final content = Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(child: _AppLogoMark()),
                        SizedBox(height: isShort ? 16 : 24),
                        const Text(
                          'Policy Portfolio Analytics',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _kTextPrimary,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.7,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          "Your Family's Policy & Premium Tracker",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _kPrimaryDark,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.1,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Manage family policies, track premiums, explore analytics, and stay ahead of follow-ups in one place.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _kTextSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            height: 1.5,
                          ),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: state.error != null
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 20),
                                  child: _AuthStatusBanner(
                                    message: state.error!,
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                        SizedBox(height: isShort ? 20 : 30),
                        _GoogleSignInButton(
                          isLoading: state.isLoading,
                          onPressed: state.isLoading
                              ? null
                              : notifier.signInWithGoogle,
                        ),
                        if (state.isLoading) ...[
                          const SizedBox(height: 10),
                          const Text(
                            'Connecting to your Google account…',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _kTextMuted,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                        SizedBox(height: isShort ? 12 : 16),
                        const _OrDivider(),
                        SizedBox(height: isShort ? 12 : 16),
                        _DemoModeButton(
                          onPressed: state.isLoading
                              ? null
                              : notifier.enterDemoMode,
                        ),
                        SizedBox(height: isShort ? 16 : 22),
                        const Text.rich(
                          TextSpan(
                            children: [
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Padding(
                                  padding: EdgeInsets.only(right: 5),
                                  child: Icon(
                                    Icons.verified_user_outlined,
                                    size: 14,
                                    color: _kTextMuted,
                                  ),
                                ),
                              ),
                              TextSpan(
                                text:
                                    'Uses your Google Sheet. Demo Mode loads sample data only.',
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _kTextMuted,
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      ],
                    );

                    final wrappedContent = isWide
                        ? Container(
                            decoration: BoxDecoration(
                              color: _kSurface,
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(color: _kBorder),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x0A0F172A),
                                  blurRadius: 28,
                                  offset: Offset(0, 10),
                                ),
                              ],
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: 38,
                              vertical: isShort ? 26 : 40,
                            ),
                            child: content,
                          )
                        : content;

                    // Waves live inside the scroll layout below the hero content
                    // so they hug the bottom edge on tall screens and never overlap
                    // text on small screens or large font scales.
                    return SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(height: isShort ? 0 : 8),
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                24,
                                topPadding,
                                24,
                                isShort ? 12 : (isWide ? 28 : 24),
                              ),
                              child: Center(
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 420),
                                  child: wrappedContent,
                                ),
                              ),
                            ),
                            _BottomWaves(height: waveHeight),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoogleSignInButton extends StatelessWidget {
  final bool isLoading;
  final VoidCallback? onPressed;

  const _GoogleSignInButton({
    required this.isLoading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(14),
        boxShadow: isLoading
            ? const []
            : const [
                BoxShadow(
                  color: Color(0x0D0F172A),
                  blurRadius: 12,
                  spreadRadius: -1,
                  offset: Offset(0, 3),
                ),
              ],
      ),
      child: Material(
        color: _kSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: isLoading ? _kSoftEmeraldBorder : _kBorder,
            width: 1.2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed)) {
              return _kPrimary.withValues(alpha: 0.08);
            }
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.focused)) {
              return _kPrimary.withValues(alpha: 0.04);
            }
            return null;
          }),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 14,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isLoading)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(_kPrimary),
                      ),
                    )
                  else
                    const _GoogleLogoMark(size: 20),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      isLoading ? 'Signing in...' : 'Continue with Google',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: isLoading ? _kTextSecondary : _kTextPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 15.5,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DemoModeButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const _DemoModeButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;

    return Material(
      color: enabled ? _kSoftEmerald : _kSoftEmerald.withValues(alpha: 0.55),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: enabled
              ? _kSoftEmeraldBorder
              : _kSoftEmeraldBorder.withValues(alpha: 0.6),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return _kPrimary.withValues(alpha: 0.14);
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return _kPrimary.withValues(alpha: 0.08);
          }
          return null;
        }),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 14,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.play_circle_outline_rounded,
                  size: 20,
                  color: enabled
                      ? _kPrimaryDark
                      : _kPrimaryDark.withValues(alpha: 0.5),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Try Demo Mode',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: enabled
                          ? _kPrimaryDark
                          : _kPrimaryDark.withValues(alpha: 0.55),
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: Divider(color: _kBorder, height: 1)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'or',
            style: TextStyle(
              color: _kTextMuted,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(child: Divider(color: _kBorder, height: 1)),
      ],
    );
  }
}

class _AuthStatusBanner extends StatelessWidget {
  final String message;

  const _AuthStatusBanner({required this.message});

  bool get _isCancelled {
    final lower = message.toLowerCase();
    return lower.contains('canceled') || lower.contains('cancelled');
  }

  @override
  Widget build(BuildContext context) {
    final cancelled = _isCancelled;
    final bgColor =
        cancelled ? const Color(0xFFFFFBEB) : const Color(0xFFFEF2F2);
    final borderColor =
        cancelled ? const Color(0xFFFDE68A) : const Color(0xFFFECACA);
    final iconColor =
        cancelled ? const Color(0xFFB45309) : const Color(0xFFDC2626);
    final titleColor =
        cancelled ? const Color(0xFF92400E) : const Color(0xFF991B1B);
    final bodyColor =
        cancelled ? const Color(0xFF78350F) : const Color(0xFF7F1D1D);

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                cancelled
                    ? Icons.info_outline_rounded
                    : Icons.error_outline_rounded,
                color: iconColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    cancelled ? 'Sign-in cancelled' : "Couldn't sign in",
                    style: TextStyle(
                      color: titleColor,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    cancelled
                        ? 'No problem — try again when ready, or explore Demo Mode.'
                        : message,
                    style: TextStyle(
                      color: bodyColor,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppLogoMark extends StatelessWidget {
  const _AppLogoMark();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 104,
        height: 104,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _kSoftEmerald,
          border: Border.all(
            color: _kSoftEmeraldBorder,
            width: 1.5,
          ),
        ),
        alignment: Alignment.center,
        child: const CustomPaint(
          size: Size(62, 68),
          painter: _ShieldChartLogoPainter(),
        ),
      ),
    );
  }
}

class _ShieldChartLogoPainter extends CustomPainter {
  const _ShieldChartLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final shieldPath = Path()
      ..moveTo(w * 0.50, h * 0.05)
      ..lineTo(w * 0.88, h * 0.19)
      ..quadraticBezierTo(w * 0.90, h * 0.20, w * 0.90, h * 0.24)
      ..lineTo(w * 0.88, h * 0.50)
      ..cubicTo(w * 0.85, h * 0.72, w * 0.69, h * 0.87, w * 0.53, h * 0.95)
      ..quadraticBezierTo(w * 0.50, h * 0.965, w * 0.47, h * 0.95)
      ..cubicTo(w * 0.31, h * 0.87, w * 0.15, h * 0.72, w * 0.12, h * 0.50)
      ..lineTo(w * 0.10, h * 0.24)
      ..quadraticBezierTo(w * 0.10, h * 0.20, w * 0.12, h * 0.19)
      ..close();

    final gradient = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [_kAccent, _kPrimary],
    ).createShader(Rect.fromLTWH(0, 0, w, h));

    // White shield interior matching the mockup emblem.
    canvas.drawPath(
      shieldPath,
      Paint()
        ..color = _kSurface
        ..style = PaintingStyle.fill,
    );

    // Crisp emerald gradient shield border.
    canvas.drawPath(
      shieldPath,
      Paint()
        ..shader = gradient
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.085
        ..strokeJoin = StrokeJoin.round,
    );

    // Three rising analytics bars inside the shield.
    final barPaint = Paint()
      ..shader = gradient
      ..style = PaintingStyle.fill;

    final barWidth = w * 0.115;
    final baseline = h * 0.70;
    final radius = Radius.circular(barWidth * 0.35);

    final bars = <(double leftFraction, double heightFraction)>[
      (0.28, 0.17),
      (0.442, 0.27),
      (0.605, 0.37),
    ];

    for (final bar in bars) {
      final left = w * bar.$1;
      final barHeight = h * bar.$2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, baseline - barHeight, barWidth, barHeight),
          radius,
        ),
        barPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GoogleLogoMark extends StatelessWidget {
  final double size;

  const _GoogleLogoMark({this.size = 20});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: const _GoogleLogoPainter(),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final stroke = s * 0.19;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      s - stroke,
      s - stroke,
    );

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Red top arc
    canvas.drawArc(rect, -2.35, 1.65, false, arcPaint(const Color(0xFFEA4335)));
    // Yellow left arc
    canvas.drawArc(rect, 2.35, 1.58, false, arcPaint(const Color(0xFFFBBC05)));
    // Green bottom arc
    canvas.drawArc(rect, 0.72, 1.65, false, arcPaint(const Color(0xFF34A853)));
    // Blue right-bottom arc
    canvas.drawArc(rect, -0.10, 0.85, false, arcPaint(const Color(0xFF4285F4)));

    // Blue horizontal crossbar
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          s * 0.50,
          s * 0.50 - stroke * 0.48,
          s * 0.49,
          stroke * 0.96,
        ),
        Radius.circular(stroke * 0.12),
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TopAmbientGlow extends StatelessWidget {
  const _TopAmbientGlow();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        height: 440,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _kAccent.withValues(alpha: 0.10),
              _kAccent.withValues(alpha: 0.04),
              _kBackground.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.45, 1.0],
          ),
        ),
      ),
    );
  }
}

class _BottomWaves extends StatelessWidget {
  final double height;

  const _BottomWaves({required this.height});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: const CustomPaint(painter: _BottomWavesPainter()),
      ),
    );
  }
}

class _BottomWavesPainter extends CustomPainter {
  const _BottomWavesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final backWave = Path()
      ..moveTo(0, h * 0.42)
      ..cubicTo(w * 0.22, h * 0.16, w * 0.38, h * 0.66, w * 0.62, h * 0.34)
      ..cubicTo(w * 0.80, h * 0.10, w * 0.92, h * 0.34, w, h * 0.26)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      backWave,
      Paint()
        ..color = _kAccent.withValues(alpha: 0.22)
        ..style = PaintingStyle.fill,
    );

    final frontWave = Path()
      ..moveTo(0, h * 0.66)
      ..cubicTo(w * 0.26, h * 0.36, w * 0.48, h * 0.90, w * 0.74, h * 0.54)
      ..cubicTo(w * 0.88, h * 0.34, w * 0.95, h * 0.48, w, h * 0.42)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      frontWave,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            _kPrimary.withValues(alpha: 0.88),
            _kAccent.withValues(alpha: 0.80),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h))
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
