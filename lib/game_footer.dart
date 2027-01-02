import 'dart:ui' as ui;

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
      Positioned.fill(
        top: overlap,
        child: Image.asset(
          'assets/ui/footer/footer_bg.webp',
          key: const ValueKey('footer-background'),
          fit: BoxFit.fill,
          excludeFromSemantics: true,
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
                        child: ExcludeSemantics(
                          child: _FooterItem(
                            id: destination.id,
                            label: destination.label,
                            asset: destination.asset,
                            selected: selectedIndex == index,
                          ),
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

class _FooterItem extends StatelessWidget {
  const _FooterItem({
    required this.id,
    required this.label,
    required this.asset,
    required this.selected,
  });

  final String id;
  final String label;
  final String asset;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final activeHome = selected && asset == 'home';
    final icon = Image.asset(
      'assets/ui/footer/icons/${activeHome ? 'home_active' : asset}.png',
      key: ValueKey('$id-icon'),
      fit: BoxFit.contain,
    );

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Positioned.fill(
          bottom: 5,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // The PNGs include their own rims. Blur the extra tile into a halo.
              if (selected)
                ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                  child: Image.asset(
                    'assets/ui/footer/footer_selected.webp',
                    fit: BoxFit.contain,
                  ),
                ),
              if (selected && !activeHome)
                ColorFiltered(
                  colorFilter: const ColorFilter.mode(
                    Color(0xFFFF805F),
                    BlendMode.modulate,
                  ),
                  child: icon,
                )
              else
                icon,
            ],
          ),
        ),
        Positioned(
          left: 1,
          right: 1,
          bottom: 3,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              key: ValueKey('$id-label'),
              maxLines: 1,
              style: const TextStyle(
                fontSize: 16,
                height: 1.12,
                fontWeight: FontWeight.w900,
                color: Color(0xFFFFF6DF),
                shadows: [
                  Shadow(color: Color(0xFF471E10), offset: Offset(-1.5, -1.5)),
                  Shadow(color: Color(0xFF471E10), offset: Offset(0, -2)),
                  Shadow(color: Color(0xFF471E10), offset: Offset(1.5, -1.5)),
                  Shadow(color: Color(0xFF471E10), offset: Offset(2, 0)),
                  Shadow(color: Color(0xFF471E10), offset: Offset(1.5, 1.5)),
                  Shadow(color: Color(0xFF471E10), offset: Offset(0, 2)),
                  Shadow(color: Color(0xFF471E10), offset: Offset(-1.5, 1.5)),
                  Shadow(color: Color(0xFF471E10), offset: Offset(-2, 0)),
                  Shadow(color: Color(0xFF471E10), offset: Offset(0, 3)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
