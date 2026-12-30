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
    (id: 'footer-home', label: 'ホーム', asset: 'home'),
    (id: 'footer-missions', label: 'セルフケア', asset: 'daily'),
    (id: 'footer-consultation', label: '相談会', asset: 'chat'),
    (id: 'footer-town', label: 'まち', asset: 'town'),
    (id: 'footer-menu', label: 'メニュー', asset: 'menu'),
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
                            if (selectedIndex == index && destination.asset != 'home')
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
                              padding: const EdgeInsets.fromLTRB(2, 2, 2, 2),
                              child: ExcludeSemantics(
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: Image.asset(
                                        'assets/ui/footer/icons/${destination.asset == 'home' && selectedIndex == index ? 'home_active' : destination.asset}.png',
                                        key: ValueKey('${destination.id}-icon'),
                                        width: 60,
                                        fit: BoxFit.contain,
                                        excludeFromSemantics: true,
                                      ),
                                    ),
                                    SizedBox(
                                      height: 16,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          destination.label,
                                          key: ValueKey('${destination.id}-label'),
                                          maxLines: 1,
                                          style: const TextStyle(
                                            color: Color(0xFF63351F),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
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
