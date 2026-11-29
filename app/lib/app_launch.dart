import 'package:flutter/material.dart';

import 'brand_mark.dart';

/// The native launch image hands off to this short, one-shot brand animation.
class AppLaunch extends StatefulWidget {
  const AppLaunch({super.key, required this.ready, required this.child});

  final bool ready;
  final Widget child;

  @override
  State<AppLaunch> createState() => _AppLaunchState();
}

class _AppLaunchState extends State<AppLaunch> with TickerProviderStateMixin {
  late final _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  )..addStatusListener((_) => _revealWhenReady());
  late final _exit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  );
  bool _started = false;
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _entrance.value = 1;
      _revealWhenReady();
    } else if (!_started) {
      _entrance.forward();
    }
    _started = true;
  }

  @override
  void didUpdateWidget(AppLaunch oldWidget) {
    super.didUpdateWidget(oldWidget);
    _revealWhenReady();
  }

  void _revealWhenReady() {
    if (!widget.ready || !_entrance.isCompleted || _exit.isCompleted) return;
    if (_reduceMotion) {
      _exit.value = 1;
    } else if (!_exit.isAnimating) {
      _exit.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    _exit.dispose();
    super.dispose();
  }

  double _phase(double start, double end) => Interval(
    start,
    end,
    curve: Curves.easeOutCubic,
  ).transform(_entrance.value);

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_entrance, _exit]),
    child: widget.child,
    builder: (context, child) {
      final leaving = Curves.easeInOutCubic.transform(_exit.value);
      final finished = _exit.isCompleted;
      return Stack(
        fit: StackFit.expand,
        children: [
          TickerMode(
            enabled: finished,
            child: ExcludeFocus(
              excluding: !finished,
              child: ExcludeSemantics(
                excluding: !finished,
                child: IgnorePointer(
                  ignoring: !finished,
                  child: Opacity(opacity: leaving, child: child),
                ),
              ),
            ),
          ),
          if (!finished)
            Positioned.fill(
              child: Opacity(
                opacity: 1 - leaving,
                child: Transform.scale(
                  scale: 1 + leaving * .025,
                  child: _brandScene(context),
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _brandScene(BuildContext context) {
    final landing = Curves.easeOutBack.transform(
      (_entrance.value / .4).clamp(0.0, 1.0),
    );
    final title = _phase(.35, .65);
    final ripple = _phase(.16, .85);
    return Scaffold(
      key: const ValueKey('pawmap-launch'),
      backgroundColor: const Color(0xffdcece3),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Semantics(
                    label: 'PawMap, teman berbulu, cerita baru',
                    child: ExcludeSemantics(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox.square(
                            dimension: 240,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Transform.scale(
                                  scale: .75 + ripple * .25,
                                  child: Container(
                                    width: 230,
                                    height: 230,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: const Color(
                                          0xff28685e,
                                        ).withValues(alpha: .1 * ripple),
                                      ),
                                    ),
                                  ),
                                ),
                                Transform.translate(
                                  offset: Offset(0, -12 * (1 - landing)),
                                  child: Transform.scale(
                                    scale: 1 + .08 * (landing - 1),
                                    child: const BrandMark(size: 168),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Opacity(
                            opacity: title,
                            child: Transform.translate(
                              offset: Offset(0, 10 * (1 - title)),
                              child: Column(
                                children: [
                                  Text(
                                    'PawMap',
                                    style: Theme.of(context)
                                        .textTheme
                                        .displaySmall
                                        ?.copyWith(
                                          color: const Color(0xff18332f),
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -1.2,
                                        ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Teman berbulu, cerita baru',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Color(0xff42695f),
                                      fontSize: 15,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 30),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(3, (i) {
                              final step = _phase(.46 + i * .09, .65 + i * .09);
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                ),
                                child: Opacity(
                                  opacity: step,
                                  child: Transform.translate(
                                    offset: Offset(
                                      0,
                                      (i.isEven ? 3 : -3) + 6 * (1 - step),
                                    ),
                                    child: Transform.rotate(
                                      angle: i.isEven ? -.22 : .22,
                                      child: const Icon(
                                        Icons.pets_rounded,
                                        size: 18,
                                        color: Color(0xff4c8876),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
