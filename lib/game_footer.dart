import 'package:flutter/material.dart';

/// The transparent upper band remains inside the footer's tap region.
class GameFooter extends StatelessWidget {
  const GameFooter({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const double height = 70;
  static const double overlap = 18;
  static const destinations = [
    (id: 'footer-home', label: 'ホーム', asset: '09_nav_home'),
    (id: 'footer-missions', label: 'セルフケア', asset: '10_nav_quest'),
    (id: 'footer-consultation', label: '相談会', asset: '13_nav_gacya'),
    (id: 'footer-town', label: 'まち', asset: '11_nav_town'),
    (id: 'footer-menu', label: 'メニュー', asset: '21_nav_menu'),
  ];

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      const Positioned.fill(
        top: overlap,
        child: DecoratedBox(
          key: ValueKey('footer-background'),
          decoration: BoxDecoration(
            color: Color(0xFFFFF4DA),
            border: Border(top: BorderSide(color: Color(0xFFD6B57A))),
          ),
        ),
      ),
      SafeArea(
        top: false,
        child: SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, destination) in destinations.indexed)
                Expanded(
                  child: Semantics(
                    label: destination.label,
                    button: true,
                    selected: selectedIndex == index,
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        key: ValueKey(destination.id),
                        onTap: () => onSelected(index),
                        child: Stack(
                          alignment: Alignment.topCenter,
                          children: [
                            if (selectedIndex == index)
                              Positioned(
                                top: 26,
                                child: Container(
                                  width: 54,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFD898),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Image.asset(
                                'assets/kotohogu/${destination.asset}.png',
                                key: ValueKey('${destination.id}-icon'),
                                width: 60,
                                height: 64,
                                fit: BoxFit.contain,
                                excludeFromSemantics: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}
