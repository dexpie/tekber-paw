import 'package:flutter/material.dart';

/// Shared layout for the short account flows; motion follows system preference.
class AuthFlowFrame extends StatelessWidget {
  const AuthFlowFrame({
    super.key,
    required this.title,
    required this.description,
    required this.eyebrow,
    this.step,
    required this.child,
  });
  final String title, description, eyebrow;
  final int? step;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: const Color(0xffeef3ea),
      appBar: AppBar(
        backgroundColor: const Color(0xffeef3ea),
        title: const Text(
          'Akun PawMap',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) => Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, 12 * (1 - value)),
                  child: child,
                ),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: Image.asset(
                            'assets/branding/pawmap-icon.png',
                            width: 52,
                            height: 52,
                            semanticLabel: 'Kucing PawMap',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PawMap',
                                style: text.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xff183c33),
                                ),
                              ),
                              Text(
                                'Setiap titik punya cerita.',
                                style: text.bodySmall?.copyWith(
                                  color: const Color(0xff52665e),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            eyebrow,
                            style: text.labelMedium?.copyWith(
                              color: const Color(0xff28685e),
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        if (step != null)
                          Text(
                            '$step / 3',
                            style: text.labelMedium?.copyWith(
                              color: const Color(0xff52665e),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (step != null)
                      Row(
                        children: List.generate(
                          3,
                          (index) => Expanded(
                            child: AnimatedContainer(
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 220),
                              height: 4,
                              margin: EdgeInsets.only(
                                right: index == 2 ? 0 : 7,
                              ),
                              decoration: BoxDecoration(
                                color: index < step!
                                    ? const Color(0xff28685e)
                                    : const Color(0xffd5dfcf),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                    Text(
                      title,
                      style: text.headlineLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                        color: const Color(0xff183c33),
                        letterSpacing: -.7,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      description,
                      style: text.bodyLarge?.copyWith(
                        color: const Color(0xff52665e),
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(color: const Color(0xffdfe7d9)),
                      ),
                      child: Theme(
                        data: Theme.of(context).copyWith(
                          inputDecorationTheme: InputDecorationTheme(
                            filled: true,
                            fillColor: const Color(0xfff7faf5),
                            labelStyle: const TextStyle(
                              color: Color(0xff52665e),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: Color(0xffd7e2d1),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: Color(0xff28685e),
                                width: 2,
                              ),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          filledButtonTheme: FilledButtonThemeData(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(54),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ),
                        child: child,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.lock_outline_rounded,
                          size: 14,
                          color: Color(0xff52665e),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Kode dan kata sandi hanya untukmu.',
                            style: text.bodySmall?.copyWith(
                              color: const Color(0xff52665e),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
