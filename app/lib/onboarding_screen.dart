import 'package:flutter/material.dart';

import 'cat_mascot.dart';
import 'brand_mark.dart';

/// The introduction is shown before the first visit to PawMap.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _pages = [
    _PageContent(
      title: 'Temukan teman berbulu',
      description: 'Jelajahi peta dan lihat di mana kucing terakhir terlihat.',
      detail: 'Setiap titik punya cerita',
    ),
    _PageContent(
      title: 'Kenali setiap ceritanya',
      description:
          'Simpan ciri, foto, dan jejak penampakan agar kamu bisa mengenali mereka lagi.',
      detail: 'Kenalan lebih dekat',
    ),
    _PageContent(
      title: 'Tinggalkan jejak baik',
      description:
          'Catat pertemuanmu dan bantu menjaga cerita kucing di sekitarmu.',
      detail: 'Satu pertemuan berarti',
    ),
  ];
  final PageController _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_page == _pages.length - 1) {
      widget.onComplete();
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(_page + 1);
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: const Color(0xfff7faf7),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 16, 0),
                  child: Row(
                    children: [
                      const BrandMark(size: 32),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'PawMap',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: const Color(0xff18332f),
                              ),
                        ),
                      ),
                      TextButton(
                        onPressed: widget.onComplete,
                        child: const Text('Lewati'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _pages.length,
                    onPageChanged: (value) => setState(() => _page = value),
                    itemBuilder: (context, index) =>
                        _IntroPage(index: index, content: _pages[index]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        label: 'Halaman ${_page + 1} dari ${_pages.length}',
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            _pages.length,
                            (index) => AnimatedContainer(
                              duration: reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              width: _page == index ? 26 : 8,
                              height: 8,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                color: _page == index
                                    ? const Color(0xff28685e)
                                    : const Color(0xffc4d8c9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      FilledButton(
                        onPressed: _next,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xff28685e),
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(56),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: Text(
                          _page == _pages.length - 1
                              ? 'Mulai jelajah'
                              : 'Lanjut',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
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

class _PageContent {
  const _PageContent({
    required this.title,
    required this.description,
    required this.detail,
  });
  final String title, description, detail;
}

class _IntroPage extends StatelessWidget {
  const _IntroPage({required this.index, required this.content});
  final int index;
  final _PageContent content;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                height: (constraints.maxHeight * .48).clamp(190.0, 330.0),
                child: _Illustration(index: index),
              ),
              const SizedBox(height: 28),
              Text(
                content.detail,
                style: text.labelLarge?.copyWith(
                  color: const Color(0xff386d62),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                content.title,
                style: text.headlineMedium?.copyWith(
                  color: const Color(0xff18332f),
                  fontWeight: FontWeight.w800,
                  height: 1.13,
                  letterSpacing: -.6,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                content.description,
                style: text.bodyLarge?.copyWith(
                  color: const Color(0xff526861),
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration({required this.index});
  final int index;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: ColoredBox(
        color: const Color(0xffdfefe4),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(child: CustomPaint(painter: _ScenePainter(index))),
            if (index == 0) ...[
              const Positioned(
                right: 26,
                top: 26,
                child: _Bubble(
                  icon: Icons.location_on_rounded,
                  color: Color(0xffffe6ac),
                ),
              ),
              const Positioned(
                left: 28,
                bottom: 30,
                child: _Bubble(
                  icon: Icons.pets_rounded,
                  color: Color(0xffffffff),
                ),
              ),
              const BrandMark(size: 174),
            ] else if (index == 1) ...[
              Transform.rotate(
                angle: -.07,
                child: Container(
                  width: 180,
                  height: 195,
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 30),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x24286359),
                        blurRadius: 18,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xffffe6ac),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: const Center(child: CatMascot(size: 138)),
                  ),
                ),
              ),
              const Positioned(
                right: 28,
                bottom: 36,
                child: _Bubble(
                  icon: Icons.favorite_rounded,
                  color: Color(0xfff8d7c9),
                ),
              ),
            ] else ...[
              const Positioned(
                top: 28,
                left: 30,
                child: _Bubble(
                  icon: Icons.pets_rounded,
                  color: Color(0xffffe6ac),
                ),
              ),
              const CatMascot(size: 175),
              const Positioned(
                right: 30,
                bottom: 30,
                child: _Bubble(
                  icon: Icons.add_location_alt_rounded,
                  color: Color(0xffffffff),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.icon, required this.color});
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Icon(icon, color: const Color(0xff28685e), size: 24),
    ),
  );
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.index);
  final int index;
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0xffc8ded0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    if (index == 0) {
      final path = Path()
        ..moveTo(-15, size.height * .34)
        ..cubicTo(
          size.width * .24,
          size.height * .43,
          size.width * .32,
          -20,
          size.width * .65,
          size.height * .15,
        )
        ..cubicTo(
          size.width * .9,
          size.height * .27,
          size.width * .7,
          size.height * .63,
          size.width + 20,
          size.height * .7,
        );
      canvas.drawPath(
        path,
        line
          ..strokeWidth = 15
          ..color = const Color(0xffeff7ed),
      );
      canvas.drawPath(
        path,
        line
          ..strokeWidth = 2
          ..color = const Color(0xffc8ded0),
      );
    } else {
      final paint = Paint()..color = const Color(0xffc8ded0);
      for (var i = 0; i < 5; i++) {
        canvas.drawCircle(
          Offset(
            size.width * (.16 + i * .17),
            size.height * (i.isEven ? .2 : .8),
          ),
          3,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ScenePainter oldDelegate) =>
      oldDelegate.index != index;
}
