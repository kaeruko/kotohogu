import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kDebugMode, SynchronousFuture;
import 'package:flutter/material.dart';

import 'area_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'celebration.dart';
import 'celebration_updates.dart';
import 'dialogue_engine.dart';
import 'dojo_ledger.dart';
import 'marche.dart';
import 'town_rules.dart';
import 'oyasumi_club.dart';
import 'oyasumi_config.g.dart';
import 'timed_events.dart';
import 'local_content_preview.dart';
import 'google_drive_content_source.dart';
import 'local_town_visitors.dart';
import 'progress.dart';
import 'remote_furniture.dart';
import 'room_layout.dart';
import 'town_transfer.dart';
import 'home_skin.dart';
import 'game_home.dart';
import 'game_footer.dart';
import 'my_room.dart';
import 'daiku_shop.dart';
import 'room_unlock_event.dart';
import 'missions_screen.dart';
import 'history_screen.dart';
import 'debug_menu_screen.dart';
import 'dev_tools.dart';
import 'resident_collection.dart';
import 'resident_conversation_dialog.dart';
import 'checkup_encouragement.dart';
import 'resident_gacha.dart';
import 'gacha_hud.dart';
import 'kotohogisu_tutorial.dart';
import 'first_care_guide.dart';
import 'story_data.dart';
import 'story_screen.dart';
import 'town_areas.dart';
import 'town_area_navigator.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    FutureLiftApp(
      controller: ProgressController(
        LocalProgressStore(SharedPreferencesAsync()),
      ),
      remoteContentLoader: loadAppTownContent,
    ),
  );
}

const ink = Color(0xFF63351F);
const teal = Color(0xFF277A70);
const orange = Color(0xFFBF4E27);
const cream = Color(0xFFFBEDD3);

class FutureLiftApp extends StatelessWidget {
  const FutureLiftApp({
    super.key,
    required this.controller,
    this.dialogueCatalog,
    this.enableTutorial = true,
    this.remoteContentLoader,
    this.townRandom,
    this.dojoLedgerStore,
    this.initialPage = 0,
    this.navigatorKey,
  }) : assert(initialPage >= 0 && initialPage <= 3);

  /// Only the separate screenshot entrypoint supplies a navigator key.
  final GlobalKey<NavigatorState>? navigatorKey;
  /// Used by the separate App Store screenshot entrypoint only.
  /// Production continues to start on the home page.
  final int initialPage;
  final ProgressController controller;
  /// Optional random stream for reproducible outings in tests.
  final math.Random? townRandom;
  /// Optional wallet for the Kotohoguma welcome gift in tests. Production
  /// uses the shared store.
  final DojoLedgerStore? dojoLedgerStore;
  final bool enableTutorial;
  /// Production entrypoint resolves the URL from Google Drive.
  /// Null keeps deterministic legacy widget tests network-independent.
  final Future<HostedTownContent> Function()? remoteContentLoader;
  /// Optional fixed catalog allows deterministic tests without asset-loading races.
  final DialogueCatalog? dialogueCatalog;

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: navigatorKey,
    title: 'FutureLift',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: teal, surface: cream),
      scaffoldBackgroundColor: cream,
      textTheme: ThemeData.light().textTheme.apply(
        bodyColor: ink,
        displayColor: ink,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Color(0xFFFFF4DA),
        indicatorColor: Color(0xFFFFD898),
      ),
    ),
    home: FutureLiftHome(
      controller: controller,
      dialogueCatalog: dialogueCatalog,
      enableTutorial: enableTutorial,
      remoteContentLoader: remoteContentLoader,
      townRandom: townRandom,
      dojoLedgerStore: dojoLedgerStore,
      initialPage: initialPage,
    ),
  );
}

class FutureLiftHome extends StatefulWidget {
  const FutureLiftHome({
    super.key,
    required this.controller,
    this.dialogueCatalog,
    this.enableTutorial = true,
    this.remoteContentLoader,
    this.townRandom,
    this.dojoLedgerStore,
    this.initialPage = 0,
  }) : assert(initialPage >= 0 && initialPage <= 3);
  /// Used by the separate App Store screenshot entrypoint only.
  /// Production continues to start on the home page.
  final int initialPage;
  final ProgressController controller;
  final math.Random? townRandom;
  /// Optional wallet for the Kotohoguma welcome gift in tests. Production
  /// uses the shared store.
  final DojoLedgerStore? dojoLedgerStore;
  final DialogueCatalog? dialogueCatalog;
  final bool enableTutorial;
  final Future<HostedTownContent> Function()? remoteContentLoader;

  @override
  State<FutureLiftHome> createState() => _FutureLiftHomeState();
}

class _FutureLiftHomeState extends State<FutureLiftHome>
    with WidgetsBindingObserver {
  final _townSceneKey = GlobalKey();
  final ScrollController _townScrollController = ScrollController();
  late int _page;
  // A debug run or explicitly opted-in TestFlight build shows the
  // developer entry directly. Store builds never include it.
  bool _developerMenuUnlocked = developerToolsAvailable;
  final _developerUnlockSequence = DeveloperMenuUnlockSequence();
  MissionPeriod _missionPeriod = MissionPeriod.daily;
  Mission _previewMission = Mission.strength;
  int _homeVisit = 0;
  TownArea _townArea = TownArea.plaza;
  TownArea? _townFacilityEntrance;
  late TownVisit _townVisit;
  bool _celebrating = false;
  bool _storyOpen = false;
  bool _tutorialSaving = false;
  // Replaying is UI-only; it must not modify persisted tutorial or mission state.
  bool _tutorialReplay = false;
  static const _tutorialSeenId = 'tutorial_kotohogisu_v1';
  static const _careGuideSeenId = 'tutorial_kotohogisu_v2';
  bool _careGuideRequested = false;

  bool _showCareGuide(Progress progress) => _careGuideRequested ||
      (widget.enableTutorial && progress.points == 0 &&
          !progress.seenDialogues.contains(_careGuideSeenId));
  Timer? _midnight;
  int _marcheDailyDialogueRotation = 0;
  bool _marcheConversationOpen = false;
  bool _clubConversationOpen = false;
  final Map<String, int> _clubRotations = {};
  // Local, per-resident rotation of the explicit morning-exercise lines.
  final Map<TownResident, int> _morningExerciseDialogueRotations = {};
  // The independent salon preview keeps a temporary read history.
  final Set<String> _previewSeenDialogues = {};
  Timer? _clubClock;
  Map<String, dynamic> get _clubConfig {
    // Deterministic tests without a remote loader use the package fixture.
    // Production never substitutes bundled content for a failed CDN request.
    if (widget.remoteContentLoader == null) return oyasumiConfig;
    final hosted = _activeHostedContent;
    if (hosted == null) {
      throw StateError('CloudFront club config was not loaded');
    }
    return hosted.clubConfig;
  }

  OyasumiScene _clubScene(Progress progress) => OyasumiScene(
    config: _clubConfig,
    saved: progress.oyasumi, owned: progress.residents.owned,
    now: controller.clock(),
    earnedKotohogi: progress.points,
    parkCleanerStarted: progress.seenDialogues.contains(
      OyasumiScene.parkCleanerUnlockId,
    ),
    marcheOpen: isMarcheOpen(progress),
    seenDialogues: progress.seenDialogues,
  );
  TownTimedEvents _timedEvents(Progress progress) => TownTimedEvents(
    now: controller.clock(), owned: progress.residents.owned,
    config: widget.remoteContentLoader == null ? null :
        _activeHostedContent!.timedEvents.config,
  );
  /// In-memory only; recreated as normal whenever the app restarts.
  SalonUnlockDebugMode _salonUnlockMode = SalonUnlockDebugMode.normal;
  static Future<DialogueCatalog>? _cachedDialogueCatalog;
  late final Future<DialogueCatalog> _dialoguesFuture;
  // A single future carries both the pinned CDN URL and matching catalog.
  Future<HostedTownContent>? _remoteContentFuture;
  HostedTownContent? _activeHostedContent;
  ProgressController get controller => widget.controller;
  StoryCatalog get _storyCatalog => widget.remoteContentLoader == null
      ? bundledStory : _activeHostedContent!.story;

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage;
    _townVisit = TownVisit(random: widget.townRandom);
    WidgetsBinding.instance.addObserver(this);
    _dialoguesFuture = widget.dialogueCatalog != null
        ? SynchronousFuture(widget.dialogueCatalog!)
        : (_cachedDialogueCatalog ??= DialogueCatalog.load());
    final loader = widget.remoteContentLoader;
    if (loader != null) _remoteContentFuture = loader();
    controller.initialize();
    _scheduleMidnight();
    _clubClock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && (_page == 0 || _page == 2)) setState(() {});
    });
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = controller.clock().toLocal();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(tomorrow.difference(now), () async {
      await controller.refreshDay();
      if (mounted) _scheduleMidnight();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      controller.refreshDay();
      _scheduleMidnight();
      _reloadLocalResidents();
    }
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _clubClock?.cancel();
    _townScrollController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static const _roomDiscoveredId = 'room_discovered';
  static const _shopNoticeId = 'daiku_shop_opened';

  /// Kotohoguma's one-time welcome gift on the first room discovery.
  static const _kotohogumaWelcomeGiftId = 'kotohoguma_welcome_gift';
  static const _kotohogumaWelcomeGiftAmount = 200;

  DojoLedgerStore get _ledgerStore =>
      widget.dojoLedgerStore ?? DojoLedgerStore.shared;

  bool _roomRumorActive(Progress progress) =>
      progress.roomUnlockEventSeen &&
      !progress.seenDialogues.contains(_roomDiscoveredId);

  String _roomRumor(Progress progress) {
    final name = progress.playerName;
    final lines = [
      'のんびり里にあたらしいおうちができたんだ。\n$nameさんへってはりがみがあったよ',
      '$nameさん、前からおうちがほしいって言ってたもんねえ',
      'ふしぎなクマのうわさ、聞いた？\n願いをかなえてくれるんだって',
      'きょうはまちじゅう、そのうわさでもちきりだよ',
      '$nameさん、のんびり里にはもういった？',
      'あのおうち、いつのまにできたんだろうねえ',
      '$nameさん、いいことがありそうだね！',
    ];
    return lines[math.Random().nextInt(lines.length)];
  }

  Future<void> _showRoomRumor(TownResident resident, Progress progress) =>
      showDialog<void>(
        context: context,
        builder: (_) => ResidentConversationDialog(
          speaker: resident,
          dialogue: DialogueEntry.parse({
            'id': 'room_rumor', 'residentId': resident.id,
            'text': _roomRumor(progress), 'priority': 0,
            'once': false, 'logic': 'all', 'conditions': [],
          }),
        ),
      );

  bool _roomOpened(Progress progress) =>
      progress.roomUnlockEventSeen &&
      progress.seenDialogues.contains(_roomDiscoveredId);

  bool _roomDiscoveryOpen = false;

  Future<void> _discoverRoom() async {
    final progress = controller.progress;
    if (progress == null || controller.busy || controller.failure != null ||
        _roomDiscoveryOpen || !progress.roomUnlockEventSeen) {
      return;
    }
    if (_roomOpened(progress)) {
      await _openRoom();
      return;
    }
    _roomDiscoveryOpen = true;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('ここは……わたしのおうち？'),
          content: Text('${progress.playerName}さんへって、はりがみがある！'),
          actions: [TextButton(onPressed: () => Navigator.pop(context, true),
              child: const Text('つぎへ'))],
        ),
      );
      if (confirmed != true || !mounted) return;
      if (!progress.seenDialogues.contains(_kotohogumaWelcomeGiftId)) {
        if (!await _grantKotohogumaWelcomeGift(progress) || !mounted) return;
      }
      if (!await controller.recordDialogueSeen(_roomDiscoveredId) || !mounted) return;
      await showDialog<void>(context: context, builder: (context) => AlertDialog(
        title: const Text('マイルームが開放されました！'),
        actions: [TextButton(onPressed: () => Navigator.pop(context),
            child: const Text('おうちに入る'))],
      ));
      if (mounted) await _openRoom();
    } finally {
      _roomDiscoveryOpen = false;
    }
  }

  /// Kotohoguma's welcome gift: 200 kotohodollar, once. The wallet is
  /// credited before the gift is marked seen, so a failed credit leaves the
  /// gift unmarked and it can be tried again; the gift is settled before the
  /// room itself is marked discovered, so it is never lost when the
  /// discovery flow is skipped afterwards.
  Future<bool> _grantKotohogumaWelcomeGift(Progress progress) async {
    try {
      await _ledgerStore.trade(-_kotohogumaWelcomeGiftAmount);
    } catch (error) {
      if (!mounted) return false;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('コトホグマからのプレゼント'),
          content: const Text('ことほドルをわたすのに失敗しちゃった。もう一度おうちに入ってみてね。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('とじる'),
            ),
          ],
        ),
      );
      return false;
    }
    if (!await controller.recordDialogueSeen(_kotohogumaWelcomeGiftId) ||
        !mounted) {
      return false;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('コトホグマ'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/characters/061_kotohoguma/idle_front_01.webp',
              height: 120,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 12),
            Text(
              'やあ、${progress.playerName}さん。ぼくはコトホグマ。見たらしあわせになれる、幸運のクマだよ。新しいおうちができたお祝いに、ことほドルを$_kotohogumaWelcomeGiftAmountあげるね。好きな家具を買って、すてきなおうちにしてね。',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('ありがとう'),
          ),
        ],
      ),
    );
    return true;
  }

  Future<void> _openRoom() async {
    final progress = controller.progress;
    if (progress == null || controller.busy || controller.failure != null) return;
    if (!_roomOpened(progress)) return;
    if (!mounted) return;
    // First entry: say the furniture shop is open. The shop itself teaches
    // the kotohodollar currency where it is used, so this stays one fact.
    // A failed save only skips the notice; entering the room still works.
    if (!progress.seenDialogues.contains(_shopNoticeId)) {
      final recorded = await controller.recordDialogueSeen(_shopNoticeId);
      if (recorded && mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('だいくさんのお店がオープンしました！'),
            content: const Text('……おれの店が開いた。家具が要るときは、声をかけな。'),
            actions: [TextButton(onPressed: () => Navigator.pop(context),
                child: const Text('わかった'))],
          ),
        );
        if (!mounted) return;
      }
    }
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MyRoom(
        playerName: progress.playerName,
        initial: progress.room,
        inventory: progress.roomInventory,
        onSave: controller.saveRoom,
      ),
    ));
  }

  Future<void> _openFurnitureShop() async {
    final progress = controller.progress;
    if (!mounted || progress == null || controller.busy ||
        controller.failure != null || !_roomOpened(progress)) {
      return;
    }
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/shopping/daiku-shop'),
      builder: (_) => DaikuShop(controller: controller),
    ));
  }

  Future<void> _openStory() async {
    if (_storyOpen ||
        controller.busy ||
        controller.progress == null ||
        controller.failure != null) {
      return;
    }
    final catalog = _storyCatalog;
    _storyOpen = true;
    try {
      final before = controller.progress!.story;
      if (before.signature != catalog.progressSignature) {
        await controller.updateStory(
          (story, _) => story.forCatalog(catalog),
        );
        if (controller.failure != null ||
            controller.progress?.story.signature != catalog.progressSignature ||
            !mounted) {
          return;
        }
        if (before.hasStarted && !controller.progress!.story.hasStarted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('お話が新しくなったので、ストーリーを最初から楽しめます。'),
            ),
          );
        }
      }
      controller.progress!.story.validateFor(
        catalog, controller.progress!.points,
      );
      await Navigator.of(context).push<void>(MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/story'),
        builder: (storyContext) => StoryScreen(
          controller: controller,
          catalog: catalog,
          onSelfCare: () {
            Navigator.of(storyContext).pop();
            _missionPeriod = MissionPeriod.daily;
            _selectPage(1);
          },
          onVisitDestination: (area) {
            final progress = controller.progress!;
            if (!area.isUnlocked(progress.points, owned: progress.residents.owned)) {
              return;
            }
            Navigator.of(storyContext).pop();
            _selectPage(2, townArea: area.guideOnly ? TownArea.shopping : area);
          },
        ),
      ));
    } finally {
      _storyOpen = false;
    }
  }

  /// マイルーム開放イベントの紙芝居を開く。見終わったら見たことを保存する。
  /// 途中で閉じた場合は未見のままにし、次回のミッション達成時にまた出す。
  Future<void> _openRoomUnlockEvent() async {
    if (controller.busy ||
        controller.progress == null ||
        controller.failure != null) {
      return;
    }
    final finished = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        settings: const RouteSettings(name: '/room-unlock-event'),
        builder: (_) => const RoomUnlockEvent(),
      ),
    );
    if (finished == true && mounted) {
      await controller.markRoomUnlockEventSeen();
    }
  }

  /// デバッグ用：マイルーム開放イベントを未見に戻してから紙芝居を開く。
  Future<void> _replayRoomUnlockEvent() async {
    await controller.resetRoomUnlockEvent();
    if (mounted) await _openRoomUnlockEvent();
  }

  Future<void> _complete(Mission mission) async {
    if (_celebrating) return;
    final catalog = _storyCatalog;
    final clubConfig = _clubConfig;
    final before = controller.progress!;
    final beforeBalance = before.residents.availableKotohogi(before.points);
    final earned = await controller.complete(mission);
    if (!mounted || !earned) return;
    // Capture one committed snapshot: lifetime mission points and the
    // spendable kotohogi wallet are different values after gacha draws.
    final after = controller.progress!;
    final balance = after.residents.availableKotohogi(after.points);
    final storyUnlocked = catalog.episodes.any((episode) =>
        !episode.isAvailable(before.points) && episode.isAvailable(after.points));
    // マイルーム開放イベント：累積ことほぎ300以上で、まだ見ていないときだけ。
    final roomEventPending =
        !after.roomUnlockEventSeen && after.points >= 300;
    _celebrating = true;
    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => Celebration(
        missionTitle: mission.title,
        total: balance,
        creditedKotohogi: balance - beforeBalance,
        explainKotohogi: before.points == 0,
        residents: after.residents.owned,
        updates: celebrationUpdates(
          before: before,
          after: after,
          clubConfig: clubConfig,
          now: controller.clock(),
        ),
        onOpenRoomEvent:
            roomEventPending ? () => Navigator.of(context).pop('room') : null,
        onOpenStory:
            storyUnlocked ? () => Navigator.of(context).pop('story') : null,
      ),
    );
    _celebrating = false;
    // Also catches a midnight that occurred while saving or celebrating.
    await controller.refreshDay();
    if (result == 'room' && mounted) {
      await _openRoomUnlockEvent();
    } else if (result == 'story' &&
        mounted &&
        (widget.remoteContentLoader == null || _activeHostedContent != null)) {
      await _openStory();
    }
  }

  /// Replays the celebration without touching the progress store.
  Future<void> _previewCelebration() async {
    if (!developerToolsAvailable ||
        _celebrating ||
        controller.busy ||
        controller.failure != null ||
        controller.progress == null) {
      return;
    }
    final total = controller.progress!.residents.availableKotohogi(
      controller.progress!.points,
    );
    final missionTitle = _previewMission.title;
    _celebrating = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => Celebration(
          missionTitle: missionTitle,
          total: total,
          preview: true,
          residents: controller.progress!.residents.owned,
        ),
      );
    } finally {
      _celebrating = false;
    }
  }

  void _replayTutorial() {
    if (!developerToolsAvailable ||
        _tutorialSaving ||
        _tutorialReplay ||
        _celebrating ||
        controller.busy ||
        controller.failure != null ||
        controller.progress == null) {
      return;
    }
    setState(() {
      _tutorialReplay = true;
      _page = 0;
      _homeVisit++;
    });
  }

  void _openCareGuide() {
    if (_tutorialSaving || _tutorialReplay || _celebrating ||
        controller.busy || controller.failure != null ||
        controller.progress == null) {
      return;
    }
    setState(() {
      _careGuideRequested = true;
      _page = 0;
      _homeVisit++;
    });
  }

  Future<void> _endCareGuide(Mission? mission) async {
    if (_tutorialSaving || controller.busy || controller.failure != null ||
        controller.progress == null) {
      return;
    }
    setState(() => _tutorialSaving = true);
    try {
      if (!controller.progress!.seenDialogues.contains(_careGuideSeenId)) {
        final saved = await controller.recordDialogueSeen(_careGuideSeenId);
        if (!mounted || !saved) return;
      }
      if (!mounted) return;
      setState(() => _careGuideRequested = false);
      if (mission != null) await _complete(mission);
    } finally {
      if (mounted) setState(() => _tutorialSaving = false);
    }
  }

  Future<void> _endTutorial({required bool openMissions}) async {
    if (_tutorialReplay) {
      // Preview-only: neither read nor mutate the saved seenDialogues flag.
      setState(() {
        _tutorialReplay = false;
        if (openMissions) _page = 1;
      });
      return;
    }
    if (_tutorialSaving || controller.busy || controller.failure != null) return;
    setState(() => _tutorialSaving = true);
    try {
      final recorded = await controller.recordDialogueSeen(_tutorialSeenId);
      if (!mounted || !recorded) return;
      if (openMissions) setState(() => _page = 1);
    } finally {
      if (mounted) setState(() => _tutorialSaving = false);
    }
  }

  /// Leaving debug previews must not strand the player in a locked area
  /// with all its navigation controls hidden.
  void _returnToUnlockedTownArea() {
    if (_salonUnlockMode != SalonUnlockDebugMode.normal ||
        controller.progress == null) {
      return;
    }
    final points = controller.progress!.points;
    if (!_townArea.isUnlocked(points, owned: controller.progress!.residents.owned)) {
      _townArea = TownArea.values.lastWhere(
        (area) => !area.guideOnly &&
            area.isUnlocked(points, owned: controller.progress!.residents.owned),
      );
    }
  }

  Future<void> _setDebugResidentOwned(String id, bool owned) async {
    final changed = await controller.setResidentOwnedForDebug(id, owned,
        catalog: _activeHostedContent?.catalog);
    if (!changed || !mounted) return;
    setState(() {
      _townVisit = TownVisit(random: widget.townRandom);
      _returnToUnlockedTownArea();
    });
  }

  void _setSalonUnlockMode(SalonUnlockDebugMode mode) {
    if (!developerToolsAvailable || controller.busy || controller.failure != null ||
        controller.progress == null) {
      return;
    }
    setState(() {
      _previewSeenDialogues.clear();
      _salonUnlockMode = mode;
      _returnToUnlockedTownArea();
    });
  }

  void _onNavigationDestinationSelected(int index) {
    // In signed developer builds, seven quick taps on the Menu tab unlock
    // the local debug tools. Regular users always see the ordinary menu.
    if (index == 4 && developerToolsAvailable && !kDebugMode &&
        !_developerMenuUnlocked) {
      if (_developerUnlockSequence.registerHistoryTap(DateTime.now())) {
        setState(() => _developerMenuUnlocked = true);
        _selectPage(4);
        return;
      }
    } else if (index != 4) {
      _developerUnlockSequence.reset();
    }
    final destination = switch (index) {
      0 => 0, // Home
      1 => 1, // Self-care
      2 => 5, // Consultation
      3 => 2, // Town
      4 => 6, // Menu
      _ => throw RangeError.index(index, const [0, 1, 2, 3, 4]),
    };
    _selectPage(destination);
  }

  int get _selectedFooterIndex => switch (_page) {
    0 => 0,
    1 => 1,
    5 => 2,
    2 => 3,
    3 || 4 || 6 => 4,
    _ => throw StateError('Unexpected page: $_page'),
  };

  void _selectPage(int index, {TownArea? townArea}) {
    setState(() {
      if (index == 2 && _page != 2) {
        _townVisit = TownVisit(random: widget.townRandom);
      }
      if (townArea != null) _townArea = townArea;
      _page = index;
      if (index == 0) _homeVisit++;
    });
  }

  void _changeTownArea(TownArea area) {
    setState(() {
      if (area.guideOnly && !_townArea.guideOnly) {
        _townFacilityEntrance = _townArea;
      } else if (!area.guideOnly) {
        _townFacilityEntrance = null;
      }
      _townArea = area;
    });
  }

  void _leaveTownFacility(Progress progress) {
    bool accessible(TownArea area) =>
        area.isUnlocked(progress.points, owned: progress.residents.owned) ||
        (developerToolsAvailable &&
            _salonUnlockMode != SalonUnlockDebugMode.normal);
    final entrance = _townFacilityEntrance;
    final destination = entrance != null && accessible(entrance)
        ? entrance
        : accessible(TownArea.shopping) ? TownArea.shopping : TownArea.plaza;
    _changeTownArea(destination);
  }

  Future<void> _openTownTransfer() async {
    if (controller.busy || controller.failure != null || controller.progress == null) return;
    final restored = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TownTransferPage(
          controller: controller,
          validate: (imported) {
            _activeHostedContent?.catalog.validateSavedResidentIds(
              imported.residents.remotelyOwnedIds,
            );
            if (_activeHostedContent != null) {
              RoomLayout.validateSavedFurniture(
                imported.room,
                imported.roomInventory.counts.keys,
              );
            }
            if (imported.story.signature == _storyCatalog.progressSignature) {
              imported.story.validateFor(_storyCatalog, imported.points);
            }
          },
        ),
      ),
    );
    if (!mounted || restored != true) return;
    setState(() {
      _careGuideRequested = false;
      _townArea = TownArea.plaza;
      _townVisit = TownVisit(random: widget.townRandom);
      _page = 0;
      _homeVisit++;
    });
  }

  Future<void> _editPlayerName() async {
    final current = controller.progress;
    if (current == null || controller.busy || controller.failure != null) return;
    final formKey = GlobalKey<FormState>();
    var editedName = current.playerName;
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, updateDialog) => AlertDialog(
          title: const Text('名前を変える'),
          content: Form(
            key: formKey,
            child: TextFormField(
              key: const ValueKey('player-name-input'),
              initialValue: current.playerName,
              onChanged: (value) => editedName = value,
              autofocus: true,
              maxLength: maxPlayerNameLength,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: '名前',
                hintText: '新しい名前',
              ),
              validator: (value) {
                final name = value ?? '';
                if (name.isEmpty) return '名前を入力してください';
                if (name != name.trim()) {
                  return '前後の空白を取り除いてください';
                }
                if (!isValidPlayerName(name)) {
                  return '12文字以内の名前を入力してください';
                }
                return null;
              },
            ),
          ),
          actions: [
            TextButton(
              key: const ValueKey('cancel-player-name'),
              onPressed: saving ? null : () => Navigator.of(dialogContext).pop(),
              child: const Text('やめる'),
            ),
            FilledButton(
              key: const ValueKey('save-player-name'),
              onPressed: saving ? null : () async {
                if (!formKey.currentState!.validate()) return;
                updateDialog(() => saving = true);
                final saved = await controller.setPlayerName(editedName);
                if (!dialogContext.mounted) return;
                if (saved || controller.failure != null) {
                  Navigator.of(dialogContext).pop();
                } else {
                  updateDialog(() => saving = false);
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showDialogue(TownResident resident, {bool inSalon = false, bool inBakery = false, bool inCommunityCenter = false, bool inNightCafe = false, bool inHerbalPharmacy = false}) async {
    if (controller.busy || controller.failure != null ||
        controller.progress == null) {
      return;
    }
    final current = controller.progress!;
    if (_roomRumorActive(current)) {
      await _showRoomRumor(resident, current);
      return;
    }
    if (resident == TownResident.c030_pig_nurse && _page == 2 &&
        _townArea == TownArea.hospital && !inSalon && !inBakery &&
        !inCommunityCenter && !inNightCafe && !inHerbalPharmacy) {
      final catalog = await _dialoguesFuture;
      if (!mounted || controller.busy || controller.failure != null ||
          controller.progress == null) {
        return;
      }
      final progress = controller.progress!;
      final now = controller.clock();
      await showDialog<void>(
        context: context,
        builder: (_) => CheckupEncouragementDialog(
          textFor: (id) => catalog.selectById(
            id: id, resident: resident, progress: progress, now: now,
            site: 'town',
          ).text,
        ),
      );
      return;
    }
    final scene = _clubScene(controller.progress!);
    final clubGroup = scene.group(resident,
      inPlaza: !inSalon && !inBakery && !inCommunityCenter && !inNightCafe && !inHerbalPharmacy && _page == 2 && _townArea == TownArea.plaza);
    if (clubGroup != null) {
      await _showClubDialogue(scene, resident, clubGroup);
      return;
    }
    final catalog = await _dialoguesFuture;
    if (!mounted || controller.failure != null) return;
    final rules = TownRules(
      controller.progress!, visit: _townVisit,
      oyasumi: _clubScene(controller.progress!),
      timedEvents: _timedEvents(controller.progress!));
    final site = inHerbalPharmacy ? 'herbal_pharmacy' :
        inNightCafe ? 'night_cafe' :
        inCommunityCenter ? 'community_center' :
        inBakery ? 'bakery' : inSalon ? 'salon' :
        _page == 2 ? 'town' : 'roster';
    final visibleIds = rules.conversationPeers(
      inHerbalPharmacy
          ? ConversationSite.herbalPharmacy
          : inNightCafe
          ? ConversationSite.nightCafe
          : inCommunityCenter
          ? ConversationSite.communityCenter
          : inBakery
          ? ConversationSite.bakery
          : inSalon
          ? ConversationSite.salon
          : _page == 2
              ? ConversationSite.town
              : ConversationSite.roster,
      area: !inSalon && !inBakery && !inCommunityCenter && !inNightCafe && !inHerbalPharmacy && _page == 2 ? _townArea : null,
      previewSalonUnowned: inSalon && developerToolsAvailable &&
          _salonUnlockMode == SalonUnlockDebugMode.forceOpen,
    );
    if (inNightCafe && !visibleIds.contains(resident.id)) return;
    final previewDialogue = inSalon && developerToolsAvailable &&
        _salonUnlockMode == SalonUnlockDebugMode.forceOpen;
    var dialogueProgress = controller.progress!;
    if (previewDialogue) {
      for (final seenId in _previewSeenDialogues) {
        dialogueProgress = dialogueProgress.markDialogueSeen(seenId);
      }
    }
    final familyOuting = !inSalon && !inBakery && !inCommunityCenter && !inNightCafe && !inHerbalPharmacy &&
        _page == 2 && _townArea == TownArea.shopping &&
        _townVisit.isFamilyOuting(
          controller.progress!.residents.owned, controller.progress!.points,
          afterOyasumiClub: controller.progress!.oyasumi.completed >= 3,
          suspended: (rules.timedEvents?.nailistOyasumiAfterWork ?? false) ||
              rules.cafeGuests.contains(familyOutingDaughter)) &&
        (resident == familyOutingMother || resident == familyOutingDaughter);
    final afterWork = site == 'town' &&
        (rules.timedEvents?.nailistOyasumiAfterWork ?? false) &&
        (resident == TownResident.c050_nailist ||
         resident == TownResident.c027_daydreamer);
    final afterWorkTurn = afterWork
        ? _townVisit.nextAfterWorkDialogue(resident) : null;
    final exerciseIds = site == 'town'
        ? rules.timedEvents?.exclusiveDialogueIds(_townArea, resident)
        : null;
    // Keep the actual town dialogue in the ordinary conversation viewer.
    // Only this completed invitation asks the scene to play the escape.
    final farmerInvitation = site == 'town' &&
        resident == TownResident.c026_farmer &&
        visibleIds.contains(TownResident.c027_daydreamer.id) &&
        _townVisit.canOfferFarmerScare;
    final line = afterWorkTurn != null
        ? catalog.selectById(
            id: afterWorkTurn.id,
            resident: afterWorkTurn.speaker,
            progress: dialogueProgress,
            now: controller.clock(),
            townResidentIds: visibleIds,
            site: site,
          )
        : exerciseIds != null
        ? (widget.remoteContentLoader == null ? catalog :
            _activeHostedContent!.timedEvents.dialogues).selectById(
            id: exerciseIds[
                (_morningExerciseDialogueRotations[resident] ?? 0) %
                    exerciseIds.length],
            resident: resident,
            progress: dialogueProgress,
            now: controller.clock(),
            townResidentIds: visibleIds,
            site: site,
          )
        : farmerInvitation
        ? catalog.selectById(
            id: '026_farmer_002',
            resident: resident,
            progress: dialogueProgress,
            now: controller.clock(),
            townResidentIds: visibleIds,
            site: site,
          )
        : familyOuting
        ? catalog.selectById(
            id: _townVisit.nextFamilyOutingDialogueId(resident),
            resident: resident,
            progress: dialogueProgress,
            now: controller.clock(),
            townResidentIds: visibleIds,
            site: site,
          )
        : catalog.select(
            resident: resident,
            progress: dialogueProgress,
            now: controller.clock(),
            townResidentIds: visibleIds,
            site: site,
          );
    if (exerciseIds != null) {
      _morningExerciseDialogueRotations[resident] =
          (_morningExerciseDialogueRotations[resident] ?? 0) + 1;
    }
    // Preview conversations still advance their *temporary* read history,
    // while ordinary conversations use the durable saved history.
    if (previewDialogue) {
      _previewSeenDialogues.add(line.id);
    } else if (!controller.progress!.seenDialogues.contains(line.id)) {
      final persisted = await controller.recordDialogueSeen(line.id);
      if (!persisted || !mounted) return;
    }
    final completed = await showDialog<bool>(
      context: context,
      builder: (context) => ResidentConversationDialog(
        speaker: afterWorkTurn?.speaker ?? resident,
        dialogue: line,
        reportCompletion: farmerInvitation,
      ),
    );
    // Tapping the final 'また話そう' returns true. A back press or tap
    // outside the dialog returns null and must not start an escape.
    if (completed == true && mounted && farmerInvitation) {
      _townVisit.requestFarmerScare();
    }
  }

  Future<void> _showClubDialogue(OyasumiScene scene, TownResident resident, String group) async {
    if (_clubConversationOpen) return;
    _clubConversationOpen = true;
    try {
    final key = '$group/${resident.id}';
    // A daytime conversation can involve only characters currently in the
    // same outdoor area. A roster conversation always stays solo.
    final peers = group == 'resting' && _page == 2
        ? TownRules(
            controller.progress!,
            visit: _townVisit,
            oyasumi: _clubScene(controller.progress!),
            timedEvents: _timedEvents(controller.progress!),
          ).conversationPeers(ConversationSite.town, area: _townArea)
        : {resident.id};
    final line = scene.dialogue(
      resident, group, _clubRotations[key] ?? 0,
      availableResidentIds: peers,
    );
      final read = await showDialog<bool>(
        context: context,
        builder: (_) => PagedConversationDialog(
          conversationId: line.id, reportCompletion: true,
          badge: group == 'resting'
              ? null
              : group == 'patrol'
                  ? 'よまわり'
                  : group == OyasumiScene.teaVisitGroup
                      ? scene.teaVisitBadge(line.id)
                      : 'ゆうぐれおやすみクラブ',
          turns: [
            for (final turn in line.turns)
              ConversationTurn(
                label: turn.resident.label,
                avatar: TownResidentAvatar(resident: turn.resident),
                text: turn.text,
              ),
          ],
        ),
      );
      if (read != true || !mounted) return;
      if (line.id == 'oyasumi_${group}_${resident.id}_intro' &&
          scene.introduction(resident, group)) {
        await controller.completeOyasumi(scene, resident, group);
      } else if (line.id == OyasumiScene.resignationId) {
        // The resignation read checkpoint must be saved before a job can begin.
        await controller.completeOyasumiResignation(scene);
      } else if (line.id == OyasumiScene.parkCleanerUnlockId ||
          line.id == scene.rumorDialogueId ||
          line.id == scene.wishDialogueId) {
        // Only a fully-read chapter becomes permanently complete.
        // Save failures retain the unplayed chapter for the next attempt.
        await controller.recordDialogueSeen(line.id);
      } else {
        _clubRotations[key] = (_clubRotations[key] ?? 0) + 1;
      }
    } finally {
      _clubConversationOpen = false;
    }
  }

  /// The stall has its own sequential story and daily conversation rotation.
  /// Reloading the app restarts only the everyday order, not the read story.
  Future<void> _visitMarche() async {
    final progress = controller.progress;
    if (_marcheConversationOpen || controller.busy ||
        controller.failure != null ||
        progress == null || !isMarcheOpen(progress)) {
      return;
    }
    _marcheConversationOpen = true;
    try {
      if (_roomRumorActive(progress)) {
        await _showRoomRumor(tonkoMarcheOwner, progress);
        return;
      }
      final catalog = await _dialoguesFuture;
      if (!mounted || controller.busy || controller.failure != null ||
          controller.progress == null ||
          !isMarcheOpen(controller.progress!)) {
        return;
      }
      final current = controller.progress!;
      final line = selectMarcheDialogue(
        catalog: catalog,
        progress: current,
        now: controller.clock(),
        dailyRotation: _marcheDailyDialogueRotation,
      );
      if (!current.seenDialogues.contains(line.id)) {
        final persisted = await controller.recordDialogueSeen(line.id);
        if (!persisted || !mounted) return;
      }
      if (tonkoMarcheDailyDialogueIds.contains(line.id)) {
        _marcheDailyDialogueRotation++;
      }
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => ResidentConversationDialog(
          speaker: tonkoMarcheOwner,
          dialogue: line,
        ),
      );
    } finally {
      _marcheConversationOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<HostedTownContent>(
    future: _remoteContentFuture,
    builder: (context, hostedSnapshot) {
      if (_remoteContentFuture != null && hostedSnapshot.hasError) {
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '配信設定または住民データを取得できないため、停止しました。',
                      key: ValueKey('town-remote-content-error'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      '${hostedSnapshot.error}\n${hostedSnapshot.stackTrace}',
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _reloadLocalResidents,
                      child: const Text('再試行'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
      if (_remoteContentFuture != null && !hostedSnapshot.hasData) {
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      }
      _activeHostedContent = hostedSnapshot.data;
      if (_activeHostedContent != null) {
        // Remote furniture merges into the room choices from here on.
        RemoteFurnitureCatalog.install(_activeHostedContent!.furniture);
      }
      return FutureBuilder<DialogueCatalog>(
    future: _dialoguesFuture,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: SelectableText(
                  'セリフデータを確認できないため、停止しました。\n'
                  'assets/dialogues/dialogues.json\n'
                  '${snapshot.error}\n${snapshot.stackTrace}',
                  key: const ValueKey('dialogue-load-error'),
                ),
              ),
            ),
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      }
      return _buildWithProgress();
    },
      );
    },
  );

  /// One fixed safe-area HUD for every page in the main navigation.
  /// The full-screen wallpaper remains continuous behind the header.
  Widget _pageWithSharedHeader(
    Progress progress,
    Widget page, {
    String backgroundAsset = 'assets/kotohogu/town_background.png',
  }) => Stack(
    fit: StackFit.expand,
    children: [
      Positioned.fill(
        child: Image.asset(
          backgroundAsset,
          key: const ValueKey('shared-page-background'),
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
      ),
      PinnedGachaHud(
        displayName: progress.playerName,
        points: progress.residents.availableKotohogi(progress.points),
        contentBuilder: (context, availableHeight) => page,
      ),
    ],
  );

  Widget _buildWithProgress() => ListenableBuilder(
    listenable: controller,
    builder: (context, child) {
      if (controller.failure case final failure?) {
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 44,
                        color: teal,
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        '記録を確認できないため、停止しました',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        '読み込み・保存・日付の確認で問題が起きました。\n'
                        'ことほぎの加算と操作を停止しています。\n'
                        '以下の診断情報を確認し、原因を解消してからアプリを再起動してください。',
                      ),
                      const SizedBox(height: 24),
                      ExpansionTile(
                        title: const Text('診断情報'),
                        children: [
                          SelectableText(
                            failure.diagnostics,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }
      final progress = controller.progress;
      if (progress == null) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (widget.remoteContentLoader != null) {
        final hosted = _activeHostedContent;
        if (hosted == null) {
          throw StateError('CDN catalog not ready for ownership validation');
        }
        try {
          hosted.catalog.validateSavedResidentIds(progress.residents.remotelyOwnedIds);
        } catch (error, stack) {
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: SelectableText(
                    '所持している住民が配信カタログに見つからないため停止しました。\n'
                    '$error\n$stack',
                    key: const ValueKey('owned-resident-catalog-error'),
                  ),
                ),
              ),
            ),
          );
        }
        try {
          RoomLayout.validateSavedFurniture(
            progress.room,
            progress.roomInventory.counts.keys,
          );
        } catch (error, stack) {
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: SelectableText(
                    '所持している家具が配信カタログに見つからないため停止しました。\n'
                    '$error\n$stack',
                    key: const ValueKey('owned-furniture-catalog-error'),
                  ),
                ),
              ),
            ),
          );
        }
      }
      try {
        // A different edition is restarted on story entry, not reinterpreted.
        if (progress.story.signature == _storyCatalog.progressSignature) {
          progress.story.validateFor(_storyCatalog, progress.points);
        }
      } on FormatException catch (error) {
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: SelectableText(
                  '保存されたストーリーの続きが配信内容に見つかりません。\n$error',
                  key: const ValueKey('story-catalog-save-error'),
                ),
              ),
            ),
          ),
        );
      }
      // Guide-only rooms use the same dedicated facility screen as the
      // community center. The town visit and conversation site stay unchanged.
      if (_page == 2 && _townArea.guideOnly) {
        return Scaffold(
          backgroundColor: const Color(0xFFFFF3DC),
          extendBodyBehindAppBar: true,
          appBar: AreaHeader(
            title: _townArea.label,
            backKey: const ValueKey('town-facility-return'),
            onBack: () => _leaveTownFacility(progress),
          ),
          body: SafeArea(child: _townWithLocalVisitors(progress)),
        );
      }
      return Scaffold(
        extendBody: true,
        body: Builder(
          builder: (context) => MediaQuery(
            // Reserve only the opaque footer and system inset.
            data: MediaQuery.of(context).copyWith(
              padding: MediaQuery.paddingOf(context).copyWith(
                bottom: math.max(
                  0.0,
                  MediaQuery.paddingOf(context).bottom - GameFooter.overlap,
                ),
              ),
            ),
            child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: _page == 0
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        GameHome(
                          key: ValueKey(_homeVisit),
                          progress: progress,
                          onMissions: () => _selectPage(1),
                          onTown: () => _selectPage(2),
                          onResident: _showDialogue,
                          night: _clubScene(progress).night,
                        ),
                        if (_tutorialReplay)
                          KotohogisuTutorial(
                            saving: _tutorialSaving,
                            onSkip: () => _endTutorial(openMissions: false),
                            onFinish: () => _endTutorial(openMissions: true),
                          )
                        else if (_showCareGuide(progress))
                          FirstCareGuide(
                            progress: progress,
                            saving: _tutorialSaving || controller.busy,
                            onSkip: () => _endCareGuide(null),
                            onTransfer: _openTownTransfer,
                            onComplete: _endCareGuide,
                          ),
                      ],
                    )
                  : _page == 1
                  ? _pageWithSharedHeader(
                      progress,
                      MissionsScreen(
                        progress: progress,
                        busy: controller.busy,
                        onComplete: _complete,
                        period: _missionPeriod,
                        drawBackground: false,
                        onPeriodChanged: (period) =>
                            setState(() => _missionPeriod = period),
                      ),
                      backgroundAsset: MissionsScreen.backgroundAsset,
                    )
                  : _page == 2
                  ? PinnedGachaHud(
                      displayName: progress.playerName,
                      points: progress.residents.availableKotohogi(
                        progress.points,
                      ),
                      contentBehindHud: true,
                      contentBuilder: (context, availableHeight) => ColoredBox(
                        color: const Color(0xFFFFF3DC),
                        // Keep the scene alive while scrolling to the gacha
                        // panel: lazily disposing its transformed semantics
                        // during route pop can leave a detached semantics node.
                        child: SingleChildScrollView(
                          key: ValueKey('page-$_page'),
                          controller: _townScrollController,
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: _town(progress, availableHeight),
                          ),
                        ),
                      ),
                    )
                  : _page == 3
                  ? _pageWithSharedHeader(
                      progress,
                      Column(
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              key: const ValueKey('history-return-menu'),
                              onPressed: () => _selectPage(6),
                              icon: const Icon(Icons.arrow_back),
                              label: const Text('メニューにもどる'),
                            ),
                          ),
                          Expanded(
                            child: HistoryScreen(
                              progress: progress,
                              busy: controller.busy,
                              drawBackground: false,
                              onClear: () async {
                                await controller.clearHistory();
                              },
                            ),
                          ),
                        ],
                      ),
                      backgroundAsset: HistoryScreen.backgroundAsset,
                    )
                  : _page == 4
                  ? _pageWithSharedHeader(
                      progress,
                      DebugMenuScreen(
                        progress: progress,
                        clubConfig: _clubConfig,
                        selectedMission: _previewMission,
                        onMissionChanged: (mission) =>
                            setState(() => _previewMission = mission),
                        onPreview: _previewCelebration,
                        onReplayTutorial: _replayTutorial,
                        onReplayRoomEvent: _replayRoomUnlockEvent,
                        onResetAll: controller.resetAllMissionsForDebug,
                        onAddTickets: controller.grantTicketsForDebug,
                        onAdvanceOyasumi: controller.advanceOyasumiForDebug,
                        onResetOyasumi: controller.resetOyasumiForDebug,
                        hostedCatalog: _activeHostedContent?.catalog,
                        onResidentOwnedChanged: _setDebugResidentOwned,
                        salonUnlockMode: _salonUnlockMode,
                        onSalonUnlockModeChanged: _setSalonUnlockMode,
                        busy: controller.busy || _celebrating,
                        drawBackground: false,
                      ),
                    )
                  : _page == 5
                  ? _pageWithSharedHeader(
                      progress,
                      ListView(
                        key: const ValueKey('consultation-page'),
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                        children: [
                          const Text(
                            '移住相談会',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'ことほぎで相談会を開いて、まちに新しい仲間を迎えよう。',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: ink),
                          ),
                          const SizedBox(height: 20),
                          ResidentGacha(
                            controller: controller,
                            onTown: () => _selectPage(2),
                          ),
                        ],
                      ),
                      backgroundAsset: villageBackground(
                        hasRoom: progress.roomUnlockEventSeen, night: false),
                    )
                  : _page == 6
                  ? _pageWithSharedHeader(
                      progress,
                      ListView(
                        key: const ValueKey('main-menu-page'),
                        padding: const EdgeInsets.all(16),
                        children: [
                          const Text(
                            'メニュー',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Card(
                            child: ListTile(
                              key: const ValueKey('menu-care-guide'),
                              leading: const Icon(Icons.help_outline),
                              title: const Text('使い方・今日の記録'),
                              subtitle: const Text('コトホギスと一緒に記録する'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: controller.busy ? null : _openCareGuide,
                            ),
                          ),
                          Card(
                            color: const Color(0xFFFFEAC6),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: const BorderSide(color: Color(0xFFB28B62)),
                            ),
                            child: ListTile(
                              key: const ValueKey('menu-story'),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8,
                              ),
                              leading: const Icon(
                                Icons.menu_book_rounded,
                                size: 36,
                                color: Color(0xFF895331),
                              ),
                              title: const Text(
                                'ストーリー',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: ink,
                                ),
                              ),
                              subtitle: const Text(
                                'みんなのまちの小さなお話',
                                style: TextStyle(color: ink),
                              ),
                              trailing: const Icon(Icons.chevron_right, color: ink),
                              onTap: controller.busy ? null : _openStory,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Card(
                            child: ListTile(
                              key: const ValueKey('menu-change-name'),
                              leading: const Icon(Icons.edit_rounded),
                              title: const Text('名前を変える'),
                              subtitle: Text(progress.playerName),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: controller.busy ? null : _editPlayerName,
                            ),
                          ),
                          Card(
                            child: ListTile(
                              key: const ValueKey('menu-history'),
                              leading: uiPart('12_nav_history', width: 48, height: 48),
                              title: const Text('履歴'),
                              subtitle: const Text('これまでにできたことを振り返る'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _selectPage(3),
                            ),
                          ),
                          Card(
                            child: ListTile(
                              key: const ValueKey('menu-town-transfer'),
                              leading: const Icon(Icons.move_to_inbox_outlined),
                              title: const Text('まちのお引っ越し'),
                              subtitle: const Text('機種変更・データの引き継ぎ'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: controller.busy ? null : _openTownTransfer,
                            ),
                          ),
                          Card(
                            child: ListTile(
                              key: const ValueKey('menu-room'),
                              leading: const Icon(Icons.cottage_rounded),
                              title: const Text('マイルーム'),
                              subtitle: const Text('夜の森とひだまりの部屋をもようがえ'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: controller.busy || !_roomOpened(progress) ? null : _openRoom,
                            ),
                          ),
                          if (developerToolsAvailable && _developerMenuUnlocked)
                            Card(
                              child: ListTile(
                                key: const ValueKey('menu-debug'),
                                leading: const Icon(Icons.developer_mode),
                                title: const Text('開発メニュー'),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => _selectPage(4),
                              ),
                            ),
                        ],
                      ),
                    )
                  : throw StateError('Unexpected page: $_page'),
            ),
          ),
        ),
          ),
        ),
        bottomNavigationBar: GameFooter(
          selectedIndex: _selectedFooterIndex,
          onSelected: (index) {
            if (_tutorialSaving ||
                _tutorialReplay ||
                _showCareGuide(progress)) {
              return;
            }
            _onNavigationDestinationSelected(index);
          },
        ),
      );
    },
  );


  void _reloadLocalResidents() {
    final loader = widget.remoteContentLoader;
    if (loader == null) return;
    setState(() {
      // The old pin cannot serve as a substitute while a fresh release loads.
      _activeHostedContent = null;
      _remoteContentFuture = loader();
    });
  }

  Future<void> _showLocalVisitor(
      HostedTownContent hosted, RemoteResident resident,
      {bool isOwned = false}) async {
    final progress = controller.progress!;
    if (_roomRumorActive(progress)) {
      final line = RemoteDialogue('room_rumor', resident.id,
          _roomRumor(progress), 0, 0, false);
      await showDialog<void>(
        context: context,
        builder: (_) => RemoteVisitorConversationDialog(
          speaker: resident, dialogue: line,
          baseUri: hosted.baseUri, isOwned: isOwned,
        ),
      );
      return;
    }
    final line = isOwned
        ? residentGreeting(hosted.catalog, resident.id,
            controller.progress!.seenDialogues)
        : visitorGreeting(hosted.catalog, resident.id);
    if (isOwned && !controller.progress!.seenDialogues.contains(line.id)) {
      final persisted = await controller.recordDialogueSeen(line.id);
      if (!persisted || !mounted) return;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => RemoteVisitorConversationDialog(
        speaker: resident,
        dialogue: line,
        baseUri: hosted.baseUri,
        isOwned: isOwned,
      ),
    );
  }

  Widget _townWithLocalVisitors(Progress progress) {
    final future = _remoteContentFuture;
    if (future == null) return _townNavigator(progress, null);
    return FutureBuilder<HostedTownContent>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: SelectableText(
                '配信データの取得に失敗したため、まちの表示を停止しました。\n'
                '${snapshot.error}\n'
                '${snapshot.stackTrace}',
                key: const ValueKey('town-remote-content-error'),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return _townNavigator(progress, snapshot.requireData);
      },
    );
  }

  Widget _townNavigator(
      Progress progress, HostedTownContent? hosted) {
    final rules = TownRules(
      progress, visit: _townVisit,
      oyasumi: _clubScene(progress), timedEvents: _timedEvents(progress));
    final visitors = hosted == null
        ? const <RemoteResident>[]
        : localVisitorsForArea(
            hosted.catalog,
            _townArea,
            lifetimePoints: progress.points,
            visit: _townVisit,
            owned: progress.residents.owned,
            ownedRemoteIds: progress.residents.remotelyOwnedIds,
          );
    return Stack(
      fit: StackFit.expand,
      children: [
        TownAreaNavigator(
          sceneKey: _townSceneKey,
          area: _townArea,
          visit: _townVisit,
          onAreaChanged: _changeTownArea,
          onExitFacility: () => _leaveTownFacility(progress),
          lifetimePoints: progress.points,
          residents: progress.residents.owned,
          afterOyasumiClub: progress.oyasumi.completed >= 3,
          remoteVisitors: visitors,
          remoteContentBaseUri: hosted?.baseUri,
          onRemoteVisitor: hosted == null ? null : (resident) {
            final isOwned = progress.residents.counts.containsKey(resident.id);
            if (!isOwned) {
              throw StateError('Unowned resident dialogue blocked: ${resident.id}');
            }
            return _showLocalVisitor(hosted, resident, isOwned: isOwned);
          },
          salonUnlockMode: developerToolsAvailable
              ? _salonUnlockMode : SalonUnlockDebugMode.normal,
          onResident: _showDialogue,
          onBakeryResident: (resident) =>
              _showDialogue(resident, inBakery: true),
          onHerbalPharmacyResident: (resident) =>
              _showDialogue(resident, inHerbalPharmacy: true),
          onSalonResident: (resident) =>
              _showDialogue(resident, inSalon: true),
          onCommunityCenterResident: (resident) =>
              _showDialogue(resident, inCommunityCenter: true),
          onNightCafeResident: (resident) =>
              _showDialogue(resident, inNightCafe: true),
          marcheOpen: rules.marcheOpen,
          oyasumi: rules.oyasumi,
          clock: controller.clock,
          timedEvents: rules.timedEvents,
          onVisitMarche: _visitMarche,
          roomSign: !progress.roomUnlockEventSeen ? null :
              _roomOpened(progress) ? progress.playerName :
              '${progress.playerName}さんへ',
          roomDiscovered: _roomOpened(progress),
          onEnterRoom: controller.busy ? null : _discoverRoom,
          onEnterFurnitureShop: _roomOpened(progress) && !controller.busy
              ? _openFurnitureShop
              : null,
        ),
      ],
    );
  }

  List<Widget> _town(Progress progress, double viewportHeight) => [
    SizedBox(
      key: const ValueKey('town-page-fullscreen'),
      height: viewportHeight,
      child: _townWithLocalVisitors(progress),
    ),
    Padding(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 24),
      child: Column(
        children: [
          Text(
            _townArea.description,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 24),
          ResidentGacha(
            controller: controller,
            onTown: () {
              if (_townScrollController.hasClients) {
                _townScrollController.jumpTo(0);
              }
            },
          ),
          const SizedBox(height: 24),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.touch_app_outlined, color: teal),
              SizedBox(width: 6),
              Flexible(child: Text('住民をタップして、おしゃべりしよう。')),
            ],
          ),
          const SizedBox(height: 22),
          const Text(
            'まちは、休んでもそのまま。\nまた来たい日に、会いにきてください。',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF627875), height: 1.8),
          ),
          const SizedBox(height: 18),
          const Text(
            'ことほぎは社会貢献をイメージしたゲーム内の値です。\n'
            '実際の介護費削減額や個人の健康効果を示すものではありません。',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: Color(0xFF627875), height: 1.6),
          ),
        ],
      ),
    ),
  ];
}
