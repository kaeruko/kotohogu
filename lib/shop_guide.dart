import 'package:flutter/material.dart';

import 'destination_ui.dart';

const _assets = 'assets/ui/destination/';
const _ink = Color(0xff502d1b);

enum _Shop { cafe, bakery, furniture, pharmacy }

class ShopGuide extends StatefulWidget {
  const ShopGuide({
    super.key,
    required this.bakery,
    required this.bakeryUnlocked,
    required this.furniture,
    required this.cafe,
  });

  final VoidCallback? bakery, furniture, cafe;
  final bool bakeryUnlocked;

  @override
  State<ShopGuide> createState() => _ShopGuideState();
}

class _ShopGuideState extends State<ShopGuide> {
  VoidCallback? _entry(_Shop shop) => switch (shop) {
    _Shop.bakery => widget.bakery,
    _Shop.furniture => widget.furniture,
    _Shop.cafe => widget.cafe,
    _Shop.pharmacy => _visitPharmacy,
  };

  Future<void> _visitPharmacy() async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/shopping/herbal-pharmacy'),
      builder: (_) => const _PharmacyRoom(),
    ));
  }

  Future<void> _open() async {
    final available = _Shop.values.where((s) => _entry(s) != null).toSet();
    final unlocked = widget.bakeryUnlocked;
    final choice = await showDialog<_Shop>(
      context: context,
      builder: (dialog) => Dialog(
        insetPadding: const EdgeInsets.all(10),
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: LayoutBuilder(builder: (context, bounds) {
            final width = bounds.maxWidth;
            final height = bounds.maxHeight.clamp(0.0, 464.0).toDouble();
            if (width < 220 || height < 170) {
              return Material(
                color: const Color(0xfffff3df),
                child: ListView(
                  children: [
                    const CloseButton(),
                    for (final shop in _Shop.values)
                      ListTile(
                        title: Text(_name(shop)),
                        enabled: available.contains(shop),
                        onTap: () => Navigator.pop(dialog, shop),
                      ),
                  ],
                ),
              );
            }
            return SizedBox(
              width: width,
              height: height,
              child: Stack(children: [
                DestinationFrame.panel.build(width: width, height: height),
                Positioned(left: 5, top: 6, child: Image.asset(
                  '${_assets}upper_left.png', width: 38, excludeFromSemantics: true)),
                Positioned(
                  top: 4, left: 46, right: 46, height: 44,
                  child: Stack(alignment: Alignment.center, children: [
                    DestinationFrame.title.build(width: width - 92, height: 44),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 27),
                      child: FittedBox(fit: BoxFit.scaleDown, child: Text(
                        '行き先を選ぶ', style: TextStyle(color: _ink,
                          fontSize: 18, fontWeight: FontWeight.bold))),
                    ),
                  ]),
                ),
                Positioned(right: 0, top: 0, child: IconButton(
                  tooltip: '閉じる',
                  onPressed: () => Navigator.pop(dialog),
                  icon: Image.asset('${_assets}close.png', width: 32),
                )),
                Positioned(
                  top: 52, left: 18, right: 18, bottom: 20,
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      const Center(child: Text('どこへ行きますか？',
                        style: TextStyle(color: _ink, fontWeight: FontWeight.bold))),
                      for (final shop in _Shop.values)
                        _row(dialog, shop, width - 36, available.contains(shop), unlocked),
                    ],
                  ),
                ),
              ]),
            );
          }),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    // The shop may have closed while the menu was open.
    final enter = _entry(choice);
    if (enter == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('今は入れません')));
      return;
    }
    enter();
  }

  String _name(_Shop shop) => switch (shop) {
    _Shop.bakery => 'くま十字',
    _Shop.furniture => 'ことほぎ家具',
    _Shop.cafe => 'こもれび',
    _Shop.pharmacy => '羊天堂',
  };

  Widget _row(BuildContext dialog, _Shop shop, double width,
      bool enabled, bool unlocked) {
    final locked = shop == _Shop.bakery && !unlocked;
    final iconSize = width >= 260 ? 48.0 : 32.0;
    final description = switch (shop) {
      _Shop.bakery => locked ? '開放条件を確認できます' : 'ケーキと焼き菓子のお店',
      _Shop.furniture => enabled ? 'お部屋の家具を見に行こう' : '今は入れません',
      _Shop.cafe => enabled ? 'コーヒーを楽しめる喫茶店' : '営業時間外です',
      _Shop.pharmacy => '漢方と薬草のお店',
    };
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        button: true, enabled: enabled,
        child: GestureDetector(
          key: ValueKey('guide-${shop.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? () => Navigator.pop(dialog, shop) : null,
          child: SizedBox(
            height: 80,
            child: Stack(alignment: Alignment.center, children: [
              DestinationFrame.row.build(width: width, height: 80),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(children: [
                  Image.asset(
                    '${_assets}guide_${shop.name}.png',
                    width: iconSize,
                    height: iconSize,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(width: 6),
                  Expanded(child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(fit: BoxFit.scaleDown, child: Text(_name(shop),
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: _ink))),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(description,
                        style: const TextStyle(fontSize: 12, color: _ink))),
                    ],
                  )),
                  const SizedBox(width: 4),
                  if (enabled)
                    Stack(alignment: Alignment.center, children: [
                      SizedBox(width: 64, height: 40, child: Image.asset(
                        '${_assets}action.png', fit: BoxFit.contain)),
                      SizedBox(width: 44, child: FittedBox(fit: BoxFit.scaleDown,
                        child: Text(locked ? '条件' : '行く', style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold, color: _ink)))),
                    ])
                  else
                    const Icon(Icons.lock_outline, color: _ink),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    key: const ValueKey('town-shop-guide'),
    button: true,
    child: Material(
      color: const Color(0xfffff2ce),
      shadowColor: const Color(0xcc401a0c),
      elevation: 5,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        side: BorderSide(color: _ink, width: 2),
        borderRadius: BorderRadius.all(Radius.circular(18)),
      ),
      child: InkWell(
        onTap: _open,
        child: SizedBox(
          width: 86,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                '${_assets}town_guide.png',
                width: 68,
                height: 68,
                excludeFromSemantics: true,
              ),
              const ColoredBox(
                color: _ink,
                child: SizedBox(
                  width: 86,
                  height: 24,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(6, 1, 6, 3),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('お店ガイド', style: TextStyle(
                        color: Color(0xfffff4d8),
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      )),
                    ),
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

class _PharmacyRoom extends StatelessWidget {
  const _PharmacyRoom();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _ink,
    body: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/kotohogu/herbal_pharmacy_background.png',
          fit: BoxFit.cover,
          semanticLabel: '羊天堂の店内',
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Material(
                color: const Color(0xfffff2ce),
                shape: const StadiumBorder(side: BorderSide(color: _ink, width: 2)),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => Navigator.of(context).pop(),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.arrow_back, color: _ink),
                        SizedBox(width: 6),
                        Text('商店街に戻る', style: TextStyle(
                          color: _ink, fontWeight: FontWeight.bold,
                        )),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
