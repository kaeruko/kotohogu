import 'package:flutter/material.dart';

import 'dojo_ledger.dart';
import 'progress.dart';
import 'resident_collection.dart';
import 'room_inventory.dart';
import 'room_item_image.dart';
import 'room_layout.dart';
import 'room_presets.dart';
import 'my_room.dart';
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
  'madoromi_forest': 'まどろみの森',
  'moonlit_grove': '月夜の段々森',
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

enum _ShopMode { buy, sell, showroom }

class _DaikuShopState extends State<DaikuShop> {
  _ShopMode mode = _ShopMode.buy;
  bool get selling => mode == _ShopMode.sell;
  RoomPreset? _viewing;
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
        child: ListView(
          shrinkWrap: true,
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

  Future<void> _applyPreset(RoomPreset preset, Progress expected, int cost) async {
    final controller = widget.controller;
    if (controller.busy || controller.failure != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('お部屋をもようがえする？'),
        content: Text(
          '現在のお部屋を「${preset.name}」に変更します。'
          '今飾っている家具は持ち物に残ります。\n\n'
          '不足分の購入：$cost ことほドル',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false),
              child: const Text('やめる')),
          FilledButton(onPressed: () => Navigator.pop(context, true),
              child: Text(cost == 0 ? 'もようがえする' : '購入してもようがえする')),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final success = await controller.applyRoomPreset(
      preset.layout, wallet: _store, expected: expected, expectedCost: cost,
    );
    if (!mounted) return;
    setState(() {
      if (success) {
        _ledger = _store.load();
        message = 'まいど！ お部屋をもようがえしたぞ。';
      } else if (controller.failure != null) {
        message = '保存できなかったよ。まちに戻って確認してね。';
      } else {
        _ledger = _store.load();
        message = '所持品や残高を確認して、もう一度選んでくれよな。';
      }
    });
  }

  void _openShowroom(RoomPreset? preset) {
    setState(() {
      _viewing = preset;
      message = null;
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  Widget _showroom(Progress progress, int balance, bool ready) {
    final viewing = _viewing;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      child: Column(
        children: [
          if (viewing != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: ready ? () => _openShowroom(null) : null,
                icon: const Icon(Icons.arrow_back),
                label: const Text('モデルルーム一覧'),
                style: TextButton.styleFrom(foregroundColor: _ink),
              ),
            ),
          for (final preset in viewing == null ? roomPresets : [viewing])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBF2),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFD9C7A7)),
                ),
                child: Column(
                  children: [
                    Text(preset.theme, style: const TextStyle(color: _ink)),
                    Text(preset.name, style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold, color: _ink,
                    )),
                    const SizedBox(height: 8),
                    Center(child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 300),
                      child: RoomPreview(
                        key: ValueKey('showroom-preview-${preset.id}'),
                        layout: preset.layout,
                      ),
                    )),
                    const SizedBox(height: 8),
                    Text(preset.description, textAlign: TextAlign.center,
                        style: const TextStyle(color: _ink)),
                    const SizedBox(height: 12),
                    if (viewing == null)
                      SizedBox(width: double.infinity, child: FilledButton(
                        key: ValueKey('showroom-view-${preset.id}'),
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF547B44)),
                        onPressed: ready ? () => _openShowroom(preset) : null,
                        child: const Text('見学する', style: TextStyle(fontSize: 16)),
                      ))
                    else
                      _presetDetails(preset, progress, balance, ready),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _presetDetails(RoomPreset preset, Progress progress, int balance, bool ready) {
    final quote = RoomPresetQuote.forLayout(preset.layout, progress.roomInventory);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('必要な家具', style: TextStyle(
          fontSize: 18, fontWeight: FontWeight.bold, color: _ink,
        )),
        const SizedBox(height: 8),
        for (final entry in quote.requiredCounts.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              SizedBox(width: 40, height: 40, child: Image(
                image: roomItemImageProvider(entry.key),
                fit: BoxFit.contain,
                excludeFromSemantics: true,
                errorBuilder: roomItemImageError,
              )),
              const SizedBox(width: 8),
              Expanded(child: Text(
                RoomInventory.catalog[entry.key]!.choices[entry.key]!,
                style: const TextStyle(color: _ink, fontSize: 15),
              )),
              const SizedBox(width: 8),
              Text('所持 ${progress.roomInventory.owned(entry.key)} / 必要 ${entry.value}',
                  style: const TextStyle(color: _ink)),
              const SizedBox(width: 6),
              if (quote.missingCounts.containsKey(entry.key))
                Text('${quote.missingCounts[entry.key]}個不足',
                  style: const TextStyle(color: Color(0xFF9D5031)))
              else
                const Icon(Icons.check_circle, color: Color(0xFF547B44),
                  semanticLabel: '所持済み'),
            ]),
          ),
        const Divider(),
        Text('不足分：${quote.total} ことほドル',
          key: const ValueKey('showroom-cost'),
          style: const TextStyle(fontSize: 20, color: _ink, fontWeight: FontWeight.bold),
        ),
        if (balance < quote.total)
          const Text('ことほドルが足りないよ。道場でためてみてね。',
            style: TextStyle(color: Color(0xFF9D5031))),
        if (widget.controller.failure != null)
          Text(widget.controller.failure!.diagnostics,
            style: const TextStyle(color: Colors.red)),
        const SizedBox(height: 12),
        FilledButton(
          key: const ValueKey('showroom-apply'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF547B44),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          onPressed: ready && balance >= quote.total
              ? () => _applyPreset(preset, progress, quote.total) : null,
          child: Text(quote.total == 0 ? 'もようがえする' : '購入してもようがえする',
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
        ),
      ],
    );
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

    return PopScope(
      canPop: !widget.controller.busy,
      child: Scaffold(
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
            // 55 / 176 keeps the title's slice bounds exact at full height.
            height: 55,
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
                      for (final tab in _ShopMode.values)
                        Expanded(child: Semantics(
                          selected: mode == tab, button: true,
                          child: InkWell(
                            onTap: ready ? () => setState(() {
                              mode = tab;
                              _viewing = null;
                              message = null;
                            }) : null,
                            child: SizedBox(
                              height: 46,
                              child: UiNineSlice(
                                key: ValueKey('daiku-shop-${tab.name}-art'),
                                assetPath: mode == tab
                                    ? '$_shop/tab_selected.png'
                                    : '$_shop/tab_normal.png',
                                sourceSize: const Size(1440, 216),
                                sourceCenter: const Rect.fromLTRB(128, 96, 1312, 184),
                                height: 46,
                                minimumCenterWidth: 76,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (tab != _ShopMode.showroom) ...[
                                      Image.asset(
                                        tab == _ShopMode.sell ? '$_shop/icon_coin.png' : '$_shop/icon_basket.png',
                                        width: 34, height: 34,
                                        fit: BoxFit.contain,
                                        excludeFromSemantics: true,
                                      ),
                                      const SizedBox(width: 6),
                                      ],
                                      Text(switch (tab) {
                                        _ShopMode.buy => '買う',
                                        _ShopMode.sell => '売る',
                                        _ShopMode.showroom => 'モデル\nルーム',
                                      },
                                        textAlign: TextAlign.center,
                                        semanticsLabel: tab == _ShopMode.showroom ? 'モデルルーム' : null,
                                        style: TextStyle(color: _ink, fontSize: 14,
                                          fontWeight: mode == tab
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
                    if (mode != _ShopMode.showroom) ...[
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
                    ],
                    if (!ready && widget.controller.failure != null)
                      const Text('保存エラー：お買い物を停止しています。', style: TextStyle(color: Colors.red)),
                  ]),
                )),
                if (mode == _ShopMode.showroom)
                  SliverToBoxAdapter(child: _showroom(progress, balance, ready))
                else if (items.isEmpty)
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
      ),
    );
  }
}
