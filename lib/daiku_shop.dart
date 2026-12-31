import 'package:flutter/material.dart';

import 'dojo_ledger.dart';
import 'progress.dart';
import 'resident_collection.dart';
import 'room_inventory.dart';
import 'room_item_image.dart';
import 'room_layout.dart';
import 'ui_nine_slice.dart';

const _shop = 'assets/ui/daiku_shop';
const _ink = Color(0xFF69432B);
const _paper = Color(0xFFFFF4DF);

/// Display names for furniture themes, in bottom-sheet order.
/// `rose_cottage` is the grandma's rose room, renamed めがぽめハウス
/// at the user's request. `sunlit` is the ひだまりの部屋 from
/// assets/room/README.md, `night_forest` is 夜の森.
const _themeLabels = <String, String>{
  'sunlit': 'ひだまり',
  'night_forest': '夜の森',
  'rose_cottage': 'めがぽめハウス',
  'island': 'ことほぎ島',
};

/// The theme an item belongs to, from the asset folder it lives in.
/// Floors, wallpapers and remote items have no theme.
String? _themeOf(String item) {
  if (!RoomSlot.isBundledItem(item)) return null;
  if (item.startsWith('island_felt_')) return 'island';
  final theme = RoomSlot.assetFolder(item).split('/').last;
  return _themeLabels.containsKey(theme) ? theme : null;
}

class DaikuShop extends StatefulWidget {
  const DaikuShop({super.key, required this.controller, this.store});

  final ProgressController controller;

  /// Kotohodollar wallet. Defaults to the shared on-device wallet, like
  /// the dojo; tests pass an in-memory store.
  final DojoLedgerStore? store;

  @override
  State<DaikuShop> createState() => _DaikuShopState();
}

class _DaikuShopState extends State<DaikuShop> {
  bool selling = false;
  String category = 'all';
  String theme = 'all';
  String? message;
  late final _store = widget.store ?? DojoLedgerStore.shared;
  late Future<DojoLedger> _ledger;
  Object? _ledgerError;
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _ledger = _store.load();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Widget _art(String name, Widget child) => DecoratedBox(
    decoration: BoxDecoration(image: DecorationImage(
      image: AssetImage('$_shop/$name.png'), fit: BoxFit.fill,
    )),
    child: child,
  );

  int _available(Progress progress, String item) =>
      progress.roomInventory.owned(item) -
      (RoomInventory.placedCounts(progress.room)[item] ?? 0);

  Future<void> _pickTheme(BuildContext context, List<String> themes) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final id in themes)
              ListTile(
                key: ValueKey('daiku-shop-theme-$id'),
                title: Text(id == 'all' ? 'すべて' : _themeLabels[id]!),
                trailing: theme == id
                    ? const Icon(Icons.check, color: _ink)
                    : null,
                onTap: () => Navigator.pop(context, id),
              ),
          ],
        ),
      ),
    );
    if (!mounted || picked == null) return;
    setState(() {
      theme = picked;
    });
  }

  Future<void> _trade(String item, String label) async {
    final controller = widget.controller;
    if (controller.busy || controller.failure != null) return;
    final isSale = selling;
    final price = isSale ? RoomInventory.sellPrice(item) : RoomInventory.buyPrice(item);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isSale ? '家具を売る' : '家具を買う'),
        content: Text('$labelを$priceことほドルで${isSale ? '売る' : '買う'}？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false),
              child: const Text('やめる')),
          FilledButton(onPressed: () => Navigator.pop(context, true),
              child: Text(isSale ? '売る' : '買う')),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    DojoLedger ledger;
    try {
      ledger = await _store.load();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _ledgerError = error;
        message = 'ことほドルの読み込みに失敗したよ。まちに戻って確認してね。';
      });
      return;
    }
    if (!mounted) return;
    if (!isSale && ledger.balance < price) {
      setState(() {
        message = 'ことほドルが足りないよ。コトホグル道場でためてみてね。';
      });
      return;
    }
    // Pay with kotohodollar first, then save the inventory change. If the
    // inventory save fails, refund the kotohodollar so the two wallets
    // never drift apart on a failed trade.
    DojoLedger? paid;
    try {
      paid = await _store.trade(isSale ? -price : price);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _ledgerError = error;
        message = 'ことほドルの保存に失敗したよ。まちに戻って確認してね。';
      });
      return;
    }
    final success = isSale
        ? await controller.sellFurniture(item)
        : await controller.buyFurniture(item);
    if (!mounted) return;
    if (success) {
      setState(() {
        _ledger = Future.value(paid!);
        message = isSale ? 'また必要になったら来てくれよな。' : 'まいど！ おうちに飾ってみてくれよな。';
      });
      return;
    }
    try {
      final refunded = await _store.trade(isSale ? price : -price);
      if (!mounted) return;
      setState(() {
        _ledger = Future.value(refunded);
        message = '保存できなかったよ。まちに戻って確認してね。';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _ledgerError = error;
        message = '保存できなかったよ。まちに戻って確認してね。';
      });
    }
  }

  Widget _walletError(Object error) => Scaffold(
    backgroundColor: _paper,
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('ことほドルの読み込み・保存に失敗しました。',
                  style: TextStyle(color: _ink, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('$error',
                  textAlign: TextAlign.center, style: const TextStyle(color: _ink)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('まちに戻る'),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.controller,
    builder: (context, _) {
      final progress = widget.controller.progress;
      if (progress == null) {
        throw StateError('Furniture shop opened without saved progress');
      }
      return FutureBuilder<DojoLedger>(
        future: _ledger,
        builder: (context, snapshot) {
          final ledgerError = _ledgerError ?? snapshot.error;
          if (ledgerError != null) return _walletError(ledgerError);
          if (!snapshot.hasData) {
            return const Scaffold(
              backgroundColor: _paper,
              body: Center(child: CircularProgressIndicator()),
            );
          }
          return _shopBody(progress, snapshot.requireData.balance);
        },
      );
    },
  );

  Widget _shopBody(Progress progress, int balance) {
    final inventory = progress.roomInventory;
    final ready = !widget.controller.busy && widget.controller.failure == null;
    final catalog = RoomInventory.catalog;
    final categories = RoomCategory.values.where(
        (group) => catalog.values.any(group.slots.contains));
    final themes = [
      'all',
      for (final id in _themeLabels.keys)
        if (catalog.keys.any((item) => _themeOf(item) == id)) id,
    ];
    final items = catalog.entries.where((entry) =>
        (category == 'all' || RoomCategory.of(entry.value).name == category) &&
        (theme == 'all' || _themeOf(entry.key) == theme) &&
        (!selling || inventory.owned(entry.key) > 0)).toList();

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        toolbarHeight: 64,
        titleSpacing: 0,
        centerTitle: false,
        backgroundColor: _paper,
        foregroundColor: _ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Padding(
          padding: EdgeInsets.only(right: 8),
          child: UiNineSlice(
            key: ValueKey('daiku-shop-title-art'),
            assetPath: '$_shop/title_wood.png',
            sourceSize: Size(1440, 176),
            sourceCenter: Rect.fromLTRB(210, 80, 1230, 96),
            height: 52,
            minimumCenterWidth: 150,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('だいくさんの家具屋',
                style: TextStyle(color: _ink, fontSize: 20,
                  fontWeight: FontWeight.bold)),
            ),
          ),
        ),
        leading: BackButton(
          onPressed: () {
            if (!widget.controller.busy) Navigator.pop(context);
          },
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: Scrollbar(
              controller: _scrollController,
              thumbVisibility: true,
              child: CustomScrollView(
                controller: _scrollController,
                slivers: [
                SliverToBoxAdapter(child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: Column(children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox(width: 165, height: 44,
                        child: _art('currency_coin', Padding(
                          padding: const EdgeInsets.only(left: 8, right: 8),
                          child: Row(children: [
                            Image.asset('assets/ui/kotohodollar.webp',
                              width: 32, height: 32, fit: BoxFit.contain,
                              excludeFromSemantics: true),
                            const SizedBox(width: 4),
                            Expanded(child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text('$balance',
                                key: const ValueKey('kotohodollar-balance'),
                                semanticsLabel: '所持ことほドル $balance',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold, color: _paper)),
                            )),
                          ]),
                        ))),
                    ),
                    Row(children: [
                      Image.asset(TownResident.bear.idleAsset,
                        width: 92, height: 105, fit: BoxFit.contain),
                      Expanded(child: SizedBox(height: 96,
                        child: _art('speech_bubble', Padding(
                          padding: const EdgeInsets.fromLTRB(22, 10, 14, 12),
                          child: Center(child: Text(
                            message ?? 'おう、いらっしゃい！\nおうちの家具をさがしてるのか？',
                            style: const TextStyle(color: _ink, height: 1.3),
                            textAlign: TextAlign.center,
                          )),
                        )),
                      )),
                    ]),
                    Row(children: [
                      for (final sale in [false, true])
                        Expanded(child: Semantics(
                          selected: selling == sale, button: true,
                          child: InkWell(
                            onTap: ready ? () => setState(() {
                              selling = sale;
                              message = null;
                            }) : null,
                            child: SizedBox(
                              height: 52,
                              child: UiNineSlice(
                                key: ValueKey('daiku-shop-${sale ? 'sell' : 'buy'}-art'),
                                assetPath: selling == sale
                                    ? '$_shop/tab_selected.png'
                                    : '$_shop/tab_normal.png',
                                sourceSize: const Size(1440, 216),
                                sourceCenter: const Rect.fromLTRB(128, 96, 1312, 184),
                                height: 52,
                                minimumCenterWidth: 76,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Image.asset(
                                        sale ? '$_shop/icon_coin.png' : '$_shop/icon_basket.png',
                                        width: 34, height: 34,
                                        fit: BoxFit.contain,
                                        excludeFromSemantics: true,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(sale ? '売る' : '買う',
                                        style: TextStyle(color: _ink, fontSize: 14,
                                          fontWeight: selling == sale
                                              ? FontWeight.w900
                                              : FontWeight.normal)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )),
                    ]),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        for (final entry in <(String, String)>[
                          ('all', 'すべて'),
                          for (final group in categories) (group.name, group.label),
                        ])
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: ChoiceChip(
                              selected: category == entry.$1,
                              label: Text(entry.$2),
                              onSelected: ready ? (_) => setState(() {
                                category = entry.$1;
                              }) : null,
                            ),
                          ),
                      ]),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: InkWell(
                        key: const ValueKey('daiku-shop-theme-selector'),
                        onTap: ready ? () => _pickTheme(context, themes) : null,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBF2),
                            border: Border.all(
                                color: const Color(0xFFD9C7A7)),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(children: [
                            Expanded(child: Text(
                              theme == 'all' ? 'すべて' : _themeLabels[theme]!,
                              style: const TextStyle(color: _ink,
                                  fontWeight: FontWeight.bold),
                            )),
                            const Icon(Icons.expand_more, color: _ink),
                          ]),
                        ),
                      ),
                    ),
                    if (selling) const Padding(
                      padding: EdgeInsets.all(4),
                      child: Text('配置中の家具は売れないよ。', style: TextStyle(color: _ink)),
                    ),
                    if (!ready && widget.controller.failure != null)
                      const Text('保存エラー：お買い物を停止しています。', style: TextStyle(color: Colors.red)),
                  ]),
                )),
                if (items.isEmpty)
                  const SliverToBoxAdapter(child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('ここにはまだ家具がないよ。')),
                  ))
                else SliverPadding(
                  padding: const EdgeInsets.all(10),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 180, mainAxisExtent: 220,
                      mainAxisSpacing: 8, crossAxisSpacing: 8),
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final entry = items[index];
                      final item = entry.key;
                      final label = entry.value.choices[item]!;
                      final owned = inventory.owned(item);
                      final available = _available(progress, item);
                      final price = selling
                          ? RoomInventory.sellPrice(item)
                          : RoomInventory.buyPrice(item);
                      final canTrade = ready && (selling
                          ? available > 0
                          : balance >= price &&
                            (!RoomInventory.isSurface(item) || owned == 0));
                      return _art('panel_small', Padding(
                        padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
                        child: Column(children: [
                          Expanded(
                              child: Image(
                                  image: roomItemImageProvider(item),
                                  fit: BoxFit.contain,
                                  excludeFromSemantics: true,
                                  errorBuilder: roomItemImageError)),
                          Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center, style: const TextStyle(
                              color: _ink, fontWeight: FontWeight.bold)),
                          Text(selling ? '売れる数 $available / $owned' : '所持 $owned',
                            style: const TextStyle(color: _ink, fontSize: 12)),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Image.asset('assets/ui/kotohodollar.webp',
                                  width: 18, height: 18, fit: BoxFit.contain,
                                  excludeFromSemantics: true),
                                const SizedBox(width: 4),
                                Text('$price',
                                  semanticsLabel: '価格 $price ことほドル',
                                  style: const TextStyle(
                                    color: _ink, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                          SizedBox(width: double.infinity, child: FilledButton(
                            key: ValueKey('shop-${selling ? 'sell' : 'buy'}-$item'),
                            onPressed: canTrade ? () => _trade(item, label) : null,
                            style: FilledButton.styleFrom(
                              backgroundColor: selling ? const Color(0xFF976445) : const Color(0xFF547B44),
                              visualDensity: VisualDensity.compact,
                            ),
                            child: Text(selling ? '売る' : '買う'),
                          )),
                        ]),
                      ));
                    }, childCount: items.length),
                  ),
                ),
              ],
            ),
            )),
          ],
        ),
      ),
    );
  }
}
