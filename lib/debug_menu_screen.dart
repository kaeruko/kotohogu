import 'package:flutter/material.dart';

import 'dev_tools.dart';
import 'dojo_ledger.dart';
import 'home_skin.dart';
import 'local_content_preview.dart';
import 'progress.dart';
import 'resident_collection.dart';

/// Debug-only controls for testing celebrations, currency and resets.
class DebugMenuScreen extends StatelessWidget {
  const DebugMenuScreen({
    super.key,
    required this.progress,
    required this.clubConfig,
    required this.selectedMission,
    required this.onMissionChanged,
    required this.onPreview,
    required this.onReplayTutorial,
    required this.onReplayRoomEvent,
    required this.onResetAll,
    required this.onAddTickets,
    required this.onAdvanceOyasumi,
    required this.onResetOyasumi,
    this.hostedCatalog,
    required this.onResidentOwnedChanged,
    required this.salonUnlockMode,
    required this.onSalonUnlockModeChanged,
    required this.busy,
    this.kotohodollarStore,
    this.drawBackground = true,
  });

  final bool drawBackground;
  final Progress progress;
  final Map<String, dynamic> clubConfig;
  final Mission selectedMission;
  final ValueChanged<Mission> onMissionChanged;
  final VoidCallback onPreview;
  final VoidCallback onReplayTutorial;
  final VoidCallback onReplayRoomEvent;
  final Future<bool> Function() onResetAll;
  final Future<bool> Function(int) onAddTickets;
  final Future<bool> Function() onAdvanceOyasumi;
  final Future<bool> Function() onResetOyasumi;
  final RemoteContentCatalog? hostedCatalog;
  final Future<void> Function(String, bool) onResidentOwnedChanged;
  final SalonUnlockDebugMode salonUnlockMode;
  final ValueChanged<SalonUnlockDebugMode> onSalonUnlockModeChanged;
  final bool busy;
  final DojoLedgerStore? kotohodollarStore;

  // The same ordered chapter IDs as OyasumiScene, including the
  // post-joining stage (which has no introduction of its own).
  List<String> get _clubStageIds => [
    'solo', 'watching', 'joining', 'joined',
    for (final chapter in clubConfig['followupChapters'] as List)
      (chapter as Map<String, dynamic>)['stage'] as String,
  ];

  int get _clubIntroductionCount => _clubStageIds.length - 1;

  String get _clubStageLabel {
    final stages = _clubStageIds;
    final completed = progress.oyasumi.completed;
    if (completed < 0 || completed >= stages.length) {
      throw StateError(
        'Saved club progress $completed exceeds configured introductions '
        '(${stages.length - 1})',
      );
    }
    return clubConfig['stages'][stages[completed]]['label'] as String;
  }

  Future<void> _addTickets(BuildContext context, int amount) async {
    if (busy) return;
    final succeeded = await onAddTickets(amount);
    if (!context.mounted || !succeeded) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('テスト用ことほぎを${amount * 30}追加しました')),
    );
  }

  Future<void> _confirmReset(BuildContext context) async {
    if (busy) return;
    final shouldReset = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('全ミッションをリセットしますか？'),
        content: const Text(
          'デイリー・ウィークリー・マンスリーの達成状態を'
          'すべて未達成に戻します。\n\n'
          'ことほぎと達成履歴は残ります。'
          'もう一度「できた！」を押すと、ことほぎが再び加算されます。'
          '\n\n※ 開発・動作確認用の機能です。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            key: const ValueKey('debug-confirm-reset-missions'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('全ミッションをリセット'),
          ),
        ],
      ),
    );
    if (!context.mounted || shouldReset != true) return;
    final succeeded = await onResetAll();
    if (!context.mounted || !succeeded) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('全ミッションの達成状態をリセットしました')),
    );
  }

  Future<void> _advanceOyasumi(BuildContext context) async {
    if (busy || progress.oyasumi.completed >= 3) return;
    final succeeded = await onAdvanceOyasumi();
    if (!context.mounted || !succeeded) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('おやすみクラブを次の段階へ進めました')),
    );
  }

  Future<void> _confirmResetOyasumi(BuildContext context) async {
    if (busy || progress.oyasumi.completed == 0) return;
    final reset = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('おやすみクラブを最初からやり直しますか？'),
        content: Text(
          'ゆうぐれおやすみクラブの進行を0/$_clubIntroductionCountに戻します。'
          '通常のプレイでも最初の場面からになります。\n\n'
          'ことほぎ・ミッション・ガチャ所持・ほかの会話の既読は変更しません。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            key: const ValueKey('debug-confirm-reset-oyasumi'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('最初からやり直す'),
          ),
        ],
      ),
    );
    if (!context.mounted || reset != true) return;
    final succeeded = await onResetOyasumi();
    if (!context.mounted || !succeeded) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('おやすみクラブを最初に戻しました')),
    );
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      if (drawBackground)
        Positioned.fill(
          child: Image.asset(
            'assets/kotohogu/town_background.png',
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
      ListView(
        key: const ValueKey('debug-menu-scroll'),
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 36),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: parchment(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    uiPart('21_nav_menu', width: 55, height: 55),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'メニュー',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: wood,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  '開発用・お祝い演出の確認',
                  style: TextStyle(
                    color: wood,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 9),
                const Text(
                  '拍手と「もどる」を何度でも試せます。'
                  '\nことほぎ・達成状況・履歴は変わりません。',
                  style: TextStyle(color: wood, height: 1.65),
                ),
                const SizedBox(height: 18),
                const Text(
                  'チュートリアルの確認',
                  style: TextStyle(
                    color: wood,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'コトホギスの案内を最初から再生します。'
                  '\n閲覧記録やことほぎ、ミッションの達成状況は変わりません。',
                  style: TextStyle(color: wood, height: 1.65),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const ValueKey('debug-replay-tutorial'),
                    onPressed: busy ? null : onReplayTutorial,
                    icon: const Icon(Icons.replay_rounded),
                    label: const Text('チュートリアルをもう一度見る'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF277A70),
                      minimumSize: const Size(0, 52),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 8),
                const Text(
                  '表示するミッション',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: wood,
                  ),
                ),
                const SizedBox(height: 8),
                InputDecorator(
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: const Color(0xFFFFFAEE),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<Mission>(
                      key: const ValueKey('debug-preview-mission'),
                      isExpanded: true,
                      value: selectedMission,
                      onChanged: busy
                          ? null
                          : (mission) {
                              if (mission != null) onMissionChanged(mission);
                            },
                      items: [
                        for (final mission in Mission.values)
                          DropdownMenuItem<Mission>(
                            value: mission,
                            child: Text(
                              mission.title,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const ValueKey('debug-replay-celebration'),
                    onPressed: busy ? null : onPreview,
                    icon: const Icon(Icons.celebration_rounded),
                    label: const Text('もう一度お祝いを見る'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFB94219),
                      foregroundColor: const Color(0xFFFFF7DD),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  '紙芝居',
                  style: TextStyle(
                    color: wood,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  '紙芝居をもう一度見ます。'
                  '見終わると既読になります。途中で閉じると未見のままです。',
                  style: TextStyle(color: wood, height: 1.65),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const ValueKey('debug-replay-room-unlock-event'),
                    onPressed: busy ? null : onReplayRoomEvent,
                    icon: const Icon(Icons.replay_rounded),
                    label: const Text('紙芝居をもう一度見る'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF277A70),
                      minimumSize: const Size(0, 52),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 8),
                const Text(
                  '所持キャラクターの編集（デバッグ）',
                  style: TextStyle(color: wood, fontSize: 20,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'チェックするとガチャで獲得した状態になり、外すと所持を解除します。'
                  'ことほぎ残高は変わりません。通常のイベント・施設・会話条件が適用されます。'
                  '\n変更はセーブされます。解除すると重複分も削除されます。初期の2人は解除できません。',
                  style: TextStyle(color: wood, height: 1.6),
                ),
                ExpansionTile(
                  key: const ValueKey('debug-town-enable'),
                  title: const Text('所持キャラクターを選ぶ'),
                  subtitle: Text('所持：${progress.residents.counts.length} 匹'),
                  children: [
                    for (final resident in TownResident.values)
                      if (progress.residents.counts.containsKey(resident.id) ||
                          (hostedCatalog == null
                              ? TownResident.gachaPool.contains(resident)
                              : hostedCatalog!.gachaPool.any((r) => r.id == resident.id)))
                        CheckboxListTile(
                          key: ValueKey('debug-town-resident-${resident.id}'),
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          secondary: TownResidentAvatar(resident: resident, size: 48),
                          title: Text(resident.label),
                          subtitle: Text(resident.id),
                          value: progress.residents.counts.containsKey(resident.id),
                          onChanged: busy ||
                              ResidentCollection.initialResidentIds.contains(resident.id)
                              ? null : (checked) async {
                                if (checked != null) {
                                  await onResidentOwnedChanged(resident.id, checked);
                                }
                              },
                        ),
                    for (final resident in hostedCatalog?.characters ?? const <RemoteResident>[])
                      if (!TownResident.values.any((r) => r.id == resident.id) &&
                          (resident.inGacha || progress.residents.counts.containsKey(resident.id)))
                        CheckboxListTile(
                          key: ValueKey('debug-town-resident-${resident.id}'),
                          title: Text(resident.label),
                          subtitle: Text('${resident.id}（配信）'),
                          value: progress.residents.counts.containsKey(resident.id),
                          onChanged: busy ? null : (checked) async {
                            if (checked != null) {
                              await onResidentOwnedChanged(resident.id, checked);
                            }
                          },
                        ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 8),
                if (developerToolsAvailable) ...[
                  const Text('施設の開放テスト',
                      style: TextStyle(color: wood, fontSize: 20,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('💇 桜の美容室',
                      style: TextStyle(color: wood,
                          fontWeight: FontWeight.bold)),
                  Text(
                    '通常の状態：${isSalonUnlocked(progress.residents.owned) ? "開放" : "未開放"}'
                    '（おしゃれさんの所持で判定）',
                    key: const ValueKey('debug-salon-actual-status'),
                    style: const TextStyle(color: wood),
                  ),
                  RadioGroup<SalonUnlockDebugMode>(
                    groupValue: salonUnlockMode,
                    onChanged: (value) {
                      if (value != null && !busy) {
                        onSalonUnlockModeChanged(value);
                      }
                    },
                    child: Column(
                      children: [
                        for (final (mode, title) in [
                          (SalonUnlockDebugMode.normal, '通常の開放条件で判定'),
                          (SalonUnlockDebugMode.forceOpen, '強制開放してテスト'),
                          (SalonUnlockDebugMode.forceClosed, '強制未開放でテスト'),
                        ])
                          RadioListTile<SalonUnlockDebugMode>(
                            key: ValueKey('debug-salon-mode-${mode.name}'),
                            contentPadding: EdgeInsets.zero,
                            title: Text(title),
                            value: mode,
                            enabled: !busy,
                          ),
                      ],
                    ),
                  ),
                  Text(
                    'テスト中の状態：${isSalonAccessible(progress.residents.owned, debugMode: salonUnlockMode) ? "開放" : "未開放"}',
                    key: const ValueKey('debug-salon-effective-status'),
                    style: const TextStyle(color: wood,
                        fontWeight: FontWeight.bold),
                  ),
                  const Text(
                    '所持キャラ・ガチャ結果・既読記録は変更しません。'
                    '強制開放中は2人を仮表示して会話も試せます。'
                    '里山にも一時的に入れます。アプリ再起動で通常に戻ります。',
                    style: TextStyle(color: wood, fontSize: 12, height: 1.6),
                  ),
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 8),
                ],
                if (developerToolsAvailable) ...[
                  const Text(
                    'ゆうぐれおやすみクラブ（デバッグ）',
                    style: TextStyle(
                      color: wood,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '読了した導入：${progress.oyasumi.completed}/$_clubIntroductionCount',
                    key: const ValueKey('debug-oyasumi-progress'),
                    style: const TextStyle(
                      color: wood, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '進行段階：$_clubStageLabel',
                    key: const ValueKey('debug-oyasumi-stage'),
                    style: const TextStyle(color: wood),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '現在表示されている場面を見たいときは、まず夜の中央ひろばへ。'
                    '「今の導入をスキップして次へ」を押すと、その場面を読了済みにして次へ進みます。'
                    'たとえば2/5で押すと3/5になり、かえるくんの参加後へ進みます。'
                    'デバッグのスキップは最初の3章だけです。'
                    'その後の章は配信設定の会話・累積ことほぎ・住民所持条件で進みます。'
                    '累積ことほぎは増えません。'
                    '\n実際にクラブが現れるのは18時〜翌5時の夜で、'
                    '実際の進行は累積ことほぎ30ごとです。'
                    'おやすみくんとカエルくんをガチャで所持している必要があります。'
                    '\nほかのセーブ内容は変えません。進行は再起動後も残ります。',
                    style: TextStyle(color: wood, fontSize: 12, height: 1.6),
                  ),
                  if (!progress.residents.owned.contains(TownResident.c027_daydreamer) ||
                      !progress.residents.owned.contains(TownResident.c029_office_worker))
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        '※ おやすみくんとカエルくんの両方を所持していない場合、'
                        '進行を変えても次の場面は表示されません。',
                        style: TextStyle(color: Color(0xFF9C351C)),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        key: const ValueKey('debug-oyasumi-advance'),
                        onPressed: busy || progress.oyasumi.completed >= 3
                            ? null : () => _advanceOyasumi(context),
                        icon: const Icon(Icons.skip_next_rounded),
                        label: const Text('今の導入をスキップして次へ'),
                      ),
                      OutlinedButton.icon(
                        key: const ValueKey('debug-oyasumi-reset'),
                        onPressed: busy || progress.oyasumi.completed == 0
                            ? null : () => _confirmResetOyasumi(context),
                        icon: const Icon(Icons.restart_alt_rounded),
                        label: const Text('最初からやり直す'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 8),
                ],
                const Text(
                  'テスト用ことほぎの追加',
                  style: TextStyle(
                    color: wood,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '所持ことほぎ：${progress.residents.availableKotohogi(progress.points)}',
                  key: const ValueKey('debug-ticket-count'),
                  style: const TextStyle(color: wood),
                ),
                const SizedBox(height: 6),
                const Text(
                  '動作確認用です。達成履歴は変わりません。',
                  style: TextStyle(color: wood, fontSize: 12, height: 1.6),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      key: const ValueKey('debug-add-ticket-1'),
                      onPressed: busy ? null : () => _addTickets(context, 1),
                      icon: const Icon(Icons.confirmation_number_outlined),
                      label: const Text('ことほぎ +30'),
                    ),
                    OutlinedButton.icon(
                      key: const ValueKey('debug-add-ticket-10'),
                      onPressed: busy ? null : () => _addTickets(context, 10),
                      icon: const Icon(Icons.confirmation_number_outlined),
                      label: const Text('ことほぎ +300'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 8),
                _KotohodollarDebugSection(
                  store: kotohodollarStore ?? DojoLedgerStore.shared,
                  busy: busy,
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 8),
                const Text(
                  'ミッション達成状態のリセット',
                  style: TextStyle(
                    color: wood,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  '今日・今週・今月の達成を未達成に戻します。'
                  '\nことほぎやこれまでの履歴は残ります。',
                  style: TextStyle(color: wood, height: 1.6),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const ValueKey('debug-reset-all-missions'),
                    onPressed: busy ? null : () => _confirmReset(context),
                    icon: const Icon(Icons.restart_alt_rounded),
                    label: const Text('全ミッションをリセット'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF9C351C),
                      side: const BorderSide(color: Color(0xFF9C351C)),
                      minimumSize: const Size(0, 52),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '所持ことほぎ：${progress.residents.availableKotohogi(progress.points)}（再生しても加算されません）',
                  key: const ValueKey('debug-current-points'),
                  style: const TextStyle(color: wood, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    ],
  );
}

/// Debug-only section for topping up the kotohodollar wallet, next to the
/// kotohogi section. The balance lives in [DojoLedgerStore], so it is
/// loaded asynchronously and refreshed after every successful top-up.
class _KotohodollarDebugSection extends StatefulWidget {
  const _KotohodollarDebugSection({required this.store, required this.busy});

  final DojoLedgerStore store;
  final bool busy;

  @override
  State<_KotohodollarDebugSection> createState() =>
      _KotohodollarDebugSectionState();
}

class _KotohodollarDebugSectionState extends State<_KotohodollarDebugSection> {
  late Future<DojoLedger> _balance = widget.store.load();
  bool _adding = false;

  Future<void> _add(int amount) async {
    if (widget.busy || _adding) return;
    setState(() => _adding = true);
    try {
      final ledger = await widget.store.trade(-amount);
      if (!mounted) return;
      setState(() {
        _balance = Future.value(ledger);
        _adding = false;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('テスト用ことほドルを$amount追加しました')));
    } catch (_) {
      if (!mounted) return;
      setState(() => _adding = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('ことほドルの追加に失敗しました')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.busy || _adding;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'テスト用ことほドルの追加',
          style: TextStyle(
            color: wood,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        FutureBuilder<DojoLedger>(
          future: _balance,
          builder: (context, snapshot) {
            final balance = snapshot.data?.balance;
            return Text(
              snapshot.hasError
                  ? '所持ことほドル：読み込めませんでした'
                  : balance == null
                  ? '所持ことほドル：読み込み中…'
                  : '所持ことほドル：$balance',
              key: const ValueKey('debug-kotohodollar-balance'),
              style: const TextStyle(color: wood),
            );
          },
        ),
        const SizedBox(height: 6),
        const Text(
          '動作確認用です。道場の報酬とは別に増やせます。',
          style: TextStyle(color: wood, fontSize: 12, height: 1.6),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('debug-add-kotohodollar-30'),
              onPressed: disabled ? null : () => _add(30),
              icon: const Icon(Icons.monetization_on_outlined),
              label: const Text('ことほドル +30'),
            ),
            OutlinedButton.icon(
              key: const ValueKey('debug-add-kotohodollar-300'),
              onPressed: disabled ? null : () => _add(300),
              icon: const Icon(Icons.monetization_on_outlined),
              label: const Text('ことほドル +300'),
            ),
          ],
        ),
      ],
    );
  }
}
