import 'package:flutter/material.dart';
import 'cat_emblem.dart';

/// Persistent destinations with an animated, cat-friendly selection capsule.
class PawNavigationBar extends StatelessWidget {
  const PawNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
  });
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  static const _destinations = [
    (Icons.map_outlined, Icons.map_rounded, 'Peta'),
    (Icons.pets_outlined, Icons.pets_rounded, 'Kucing'),
    (Icons.explore_outlined, Icons.explore_rounded, 'Kabar'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profil'),
  ];
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Material(
              color: const Color(0xff18332f),
              borderRadius: BorderRadius.circular(28),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(7),
                child: Row(
                  children: List.generate(_destinations.length, (index) {
                    final destination = _destinations[index];
                    final active = index == selectedIndex;
                    return Expanded(
                      child: Semantics(
                        selected: active,
                        button: true,
                        label: destination.$3,
                        excludeSemantics: true,
                        child: Tooltip(
                          message: destination.$3,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(21),
                            onTap: () => onSelect(index),
                            child: AnimatedContainer(
                              duration: Duration(
                                milliseconds: reduced ? 0 : 220,
                              ),
                              curve: Curves.easeOutCubic,
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 4,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? const Color(0xffdcece3)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(21),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AnimatedScale(
                                    scale: active ? 1.07 : 1,
                                    duration: Duration(
                                      milliseconds: reduced ? 0 : 180,
                                    ),
                                    child: index == 1
                                        ? CatEmblem(
                                            size: 25,
                                            color: active
                                                ? const Color(0xff18332f)
                                                : const Color(0xffcedcd4),
                                          )
                                        : Icon(
                                            active
                                                ? destination.$2
                                                : destination.$1,
                                            color: active
                                                ? const Color(0xff18332f)
                                                : const Color(0xffcedcd4),
                                            size: 23,
                                          ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    destination.$3,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: active
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: active
                                          ? const Color(0xff18332f)
                                          : const Color(0xffcedcd4),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
