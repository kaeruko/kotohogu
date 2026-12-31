import 'facility_layout.dart';
import 'package:flutter/material.dart';

import 'dev_tools.dart';

// Current residents and future CDN-defined IDs share this bounded save ledger.
const int ownedResidentLimit = 512;
final RegExp residentIdPattern = RegExp(r'^[0-9]{2,}_[a-z][a-z0-9_]*$');
/// All enabled residents can appear in their assigned town area.
/// A debug-only override may include unowned/hidden residents without saving them.
/// An empty override deliberately shows no residents.
List<TownResident> visibleTownResidents(
  Iterable<TownResident> residents, {
  List<TownResident>? debugOverride,
}) {
  if (debugOverride != null) {
    if (debugOverride.toSet().length != debugOverride.length) {
      throw ArgumentError.value(
        debugOverride,
        'debugOverride',
        'Each resident may be selected only once',
      );
    }
    return List<TownResident>.unmodifiable(debugOverride);
  }
  return List<TownResident>.unmodifiable(
    residents.where((resident) => resident.walkInTown && resident.homeAreaId != 'salon'),
  );
}
/// Only obtaining the salon owner through gacha unlocks the building.
/// The fox is a resident of the salon, not its unlocking condition.
bool isSalonUnlocked(Iterable<TownResident> owned) =>
    owned.contains(TownResident.c035_beaty);

/// The pastry shop opens as soon as its patissier is owned.
bool isBakeryUnlocked(Iterable<TownResident> owned) =>
    owned.contains(TownResident.c047_patisie);

/// Temporary debug preview, never part of saved progress.
enum SalonUnlockDebugMode { normal, forceOpen, forceClosed }

bool isSalonAccessible(
  Iterable<TownResident> owned, {
  SalonUnlockDebugMode debugMode = SalonUnlockDebugMode.normal,
}) {
  final ownedOwner = isSalonUnlocked(owned);
  if (!developerToolsAvailable) return ownedOwner;
  return switch (debugMode) {
    SalonUnlockDebugMode.normal => ownedOwner,
    SalonUnlockDebugMode.forceOpen => true,
    SalonUnlockDebugMode.forceClosed => false,
  };
}

/// Facility membership comes from the CMS; ownership gates every occupant.
List<TownResident> facilityResidents(String facilityId, Iterable<TownResident> owned,
    {bool previewUnowned = false}) {
  if (previewUnowned && !developerToolsAvailable) {
    throw StateError('Unowned facility previews require debug mode');
  }
  final ownedSet = owned.toSet();
  return List<TownResident>.unmodifiable([
    for (final placement in facilityPlacements(facilityId))
      if (previewUnowned || ownedSet.contains(TownResident.fromId(placement.residentId)))
        TownResident.fromId(placement.residentId),
  ]);
}

List<TownResident> salonResidents(Iterable<TownResident> owned,
    {bool previewUnowned = false}) =>
    facilityResidents('salon', owned, previewUnowned: previewUnowned);

List<TownResident> bakeryResidents(Iterable<TownResident> owned) =>
    facilityResidents('bakery', owned);

/// The pharmacy's two hosts are present for every visit, even before gacha.
List<TownResident> herbalPharmacyResidents() => List.unmodifiable([
  for (final placement in facilityPlacements('herbal_pharmacy'))
    TownResident.fromId(placement.residentId),
]);

/// A public community centre: its instructors are present once the building
/// opens, even when they have not yet been obtained from the gacha.
const communityCenterUnlockPoints = 240;

bool isCommunityCenterUnlocked(int lifetimePoints) =>
    lifetimePoints >= communityCenterUnlockPoints;

List<TownResident> communityCenterResidents() => List.unmodifiable([
  for (final placement in facilityPlacements('community_center'))
    TownResident.fromId(placement.residentId),
]);

const applauseResidentLimit = 8;

/// Maximum spendable kotohogi; contribution totals keep growing.
const maxSpendableKotohogi = 999;

enum WalkDirection { front, back, left, right }

enum TownResident {
  // BEGIN CMS RESIDENTS
  shiba("001_shiba", "しばいぬ", "001_shiba", true, true, "", "plaza", archived: false),
  rabbit("002_usagi", "およめさん", "002_usagi", true, true, "小さな子どもを育てながら、家事や家族の暮らしを担うことほぎのまちのおよめさん。夫は商店街に新しくケーキ屋さんを開いたパティシエ。今は家庭を中心に暮らし、ときどきお店を手伝う。ご近所との交流や、店先の花を飾ることも楽しみのひとつ。家事や子育ては夫婦で工夫しながら分担している。子どもが大きくなったらパートに出るか、お店で働くか、家計やお店の状況を見て考えたい。穏やかで親しみやすいが、暮らしの現実もしっかり見ている人。", "park", archived: false),
  penguin("003_penguin", "まちの案内係", "003_penguin", false, true, "", "plaza", archived: false),
  cat("004_neko", "せんせい", "004_neko", true, true, "ことほぎのまちで長く診療を続けてきた、少し年配のかかりつけ医。病名や年齢だけで決めつけず、その人が望む暮らしを大切にしている。必要なときは専門医やほかの医療職と協力する。自身も緑内障で片目がほとんど見えなくなり、もう片方の目も眼科で定期的に診てもらっている。見え方に合う工夫をしながら、住民と同じように日々を暮らす。穏やかで聞き上手だが、言うべきことはきちんと伝える。患者さんには休息を勧める一方、自分はつい働きすぎてしまう、少しお茶目な先生。", "shopping", archived: false),
  squirrel("005_risu", "ドライバー", "005_risu", true, true, "ことほぎのまちで生まれ育った配達員。まちの道や住民のおうちに詳しいけれど、配達の仕事はまだ新人。好奇心旺盛でつい寄り道してしまうが、預かった荷物は大切に届ける。住民たちとおしゃべりしたり、道ばたの季節の変化を見つけたりするのが好き。お届け先の秘密は決して言いふらさない。", "park", archived: false),
  bear("006_kuma", "だいくさん", "006_kuma", true, true, "まちの家やお店を建て、家具やベンチを直す大工。腕はいいが口下手で、頼まれなくても壊れたものをそっと修理する。完成した建物が手を離れるのは少し寂しいけれど、そこで誰かの暮らしが始まることを喜んでいる。", "village", archived: false),
  // ignore: constant_identifier_names
  c009_chef("009_chef", "シェフ", "009_chef", true, true, "", "shopping", archived: false),
  // ignore: constant_identifier_names
  c026_farmer("026_farmer", "やすぞう", "026_farmer", true, true, "本名：多賀　康三。健康を意識している中年男性。", "park", archived: false),
  // ignore: constant_identifier_names
  c027_daydreamer("027_daydreamer", "おやすみくん", "027_daydreamer", true, true, "おしごともべんきょうもおやすみ中の子。ぼくはまだまだこれからなんだ～", "park", archived: false),
  // ignore: constant_identifier_names
  c032_miner("032_miner", "げんばくん", "032_miner", true, true, "道路や公園など、まちの土台をつくる土木工事の職人。元気いっぱいで、まちづくりが大好きな子。", "shopping", archived: false),
  // ignore: constant_identifier_names
  c036_mosa("036_mosa", "モサエド", "036_mosa", true, true, "拙者、猛者江戸（モサエド）と申す！", "plaza", archived: false),
  // ignore: constant_identifier_names
  c035_beaty("035_beaty", "おしゃれさん", "035_beaty", true, false, "美容家", "salon", archived: false),
  // ignore: constant_identifier_names
  c031_kimono_fox("031_kimono_fox", "おししょう", "031_kimono_fox", true, false, "", "salon", archived: false),
  // ignore: constant_identifier_names
  c037_tora("037_tora", "コーチ", "037_tora", false, false, "", "plaza", archived: true),
  // ignore: constant_identifier_names
  c029_office_worker("029_office_worker", "かえる", "029_office_worker", true, true, "", "plaza", archived: false),
  // ignore: constant_identifier_names
  c038_lion_lady("038_lion_lady", "リオコ", "038_lion_lady", true, true, "", "salon", archived: false),
  // ignore: constant_identifier_names
  c034_artist("034_artist", "えかきさん", "034_artist", true, true, "絵を描くのが大好きな女の子。自分の描きたい絵と、みんなに喜んでもらえる絵の間で悩みながら、少しずつ自分らしい表現を探している。", "village", archived: false),
  // ignore: constant_identifier_names
  c015_office_worker("015_office_worker", "ぶちょう", "015_office_worker", true, true, "", "plaza", archived: false),
  // ignore: constant_identifier_names
  c028_caregiver("028_caregiver", "ぱんこ先生", "028_caregiver", true, true, "67歳の女性。長年、介護の現場で高齢者の食事や暮らしを支えてきた。今も地域の介護予防活動に関わり、毎日のごはんや健康のことを住民と話すのが好き。お気に入りのピンクのエプロンがトレードマーク。食べる楽しみを大切にし、できることから少しずつ取り組むよう勧める。知識をひけらかさず、相手の気持ちを聞く頼れる先生。自分自身も40代のころ、生理が止まったのを閉経と決めつけかけた経験があり、健康の心配は専門の医師に相談する大切さを実感している。", "shopping", archived: false),
  // ignore: constant_identifier_names
  c041_pig_middle("041_pig_middle", "とんこ", "041_pig_middle", true, true, "", "village", archived: false),
  // ignore: constant_identifier_names
  c042_senior_dog("042_senior_dog", "ごんすけ", "042_senior_dog", true, true, "", "park", archived: false),
  // ignore: constant_identifier_names
  c007_hitsuji("007_hitsuji", "めりぃ", "007_hitsuji", true, true, "ことほぎ商店街で羊天堂を営む、中医学を長年学んできたおばあちゃん。薬草や季節の養生に詳しく、新しいことを知るのが大好き。最近は物忘れも増えてきた。めがぽめと一緒に暮らし、二人でお茶を飲む時間を楽しみにしている。", "plaza", archived: false),
  // ignore: constant_identifier_names
  c047_patisie("047_patisie", "パティシエ", "047_patisie", true, true, "ことほぎ商店街に新しく小さなケーキ屋さんを開いたパティシエ。お菓子作りが大好きで、自分の店を持つのが長年の夢だった。およめさんの夫で、小さな子どもの父親。味や仕上がりにこだわる一方で、仕入れ、値付け、売れ残りや家計のことまで考えなくてはならず、毎日試行錯誤している。妻がときどき店を手伝ってくれることに感謝しているが、家事も大事な仕事と考えている。忙しくても子どもと過ごす時間を大切にしたい、穏やかで働き者の人。", "plaza", archived: false),
  // ignore: constant_identifier_names
  c048_advicer("048_advicer", "しんだんし", "048_advicer", true, true, "ことほぎのまちの商店街で、個人商店や小さな会社の経営相談に乗ってきた中小企業診断士。おしゃれさんが桜の美容室を開くときも、事業計画や設備投資の相談を受けていた。今は開店したばかりのケーキ屋さんや、マルシェでお茶を売るとんこさんの話にも耳を傾ける。穏やかで数字には細かいが、夢を否定したり決断を押しつけたりはしない。店主が望む暮らしと、商売を続けるための現実を一緒に考える。税務・年金など専門外の相談では適切な専門家につなぐ。", "plaza", archived: false),
  // ignore: constant_identifier_names
  c050_nailist("050_nailist", "ネイリスト", "050_nailist", true, false, "桜の美容室で働く若いひつじのネイリスト。かわいいネイル、洋服、ヘアアクセサリーが大好きな、おしゃれで明るい女の子。お客さんが指先を見て笑顔になるのがうれしい。時々接客に疲れて家事や身だしなみが億劫になることもあるけれど、準備の手間を減らすなど、自分をいたわる小さな工夫を楽しんでいる。 おしゃべりさんの娘で、ママが大好き。仕事の合間にもママのことを思い出す。", "salon", archived: false),
  // ignore: constant_identifier_names
  c051_dog_aunt("051_dog_aunt", "おしゃべりさん", "051_dog_aunt", true, true, "ことほぎ公民館の体操教室に通う、にこにこしたおしゃべり好きのおばさま。運動が得意なわけではないけれど、顔なじみと会うのが楽しみで通っている。人の話を聞くのも好きで、静かに過ごしたい人には無理に話しかけない。はじめは知り合いがいなかったからこそ、初参加の人の気持ちがわかる。 桜の美容室で働くネイリストの母親。娘とはもともと仲良しで、娘の話を無理に聞き出さず見守っている。", "plaza", archived: false),
  // ignore: constant_identifier_names
  c052_pome("052_pome", "ぽむぽむ", "052_pome", true, true, "ちいさくてふわふわ、じぶんをほめるのがとってもじょうずなポメラニアン。しばちゃんとわんぷろするのが大好き。朝の体操では「いち、に、ぽむ、ぽむ！」。おくつをかじったり、歯みがきをいやがったりするいたずらっ子だけど、ちゃんとごめんなさいもできる。こわいときはしばちゃんのうしろにかくれる。元気がない子には、むずかしいことを言わず、となりにくっついている。自分だけじゃなく、みんなの小さな「できた！」をほめてくれる子。", "plaza", archived: false),
  // ignore: constant_identifier_names
  c053_penguin_lady("053_penguin_lady", "はるまちさん", "053_penguin_lady", true, true, "帽子のお花とピンクのマフラーが目印のペンギンの女性。公園を散歩して季節の花を眺めるのが好きで、帽子のお花をときどき替える。とんこの茶房にも顔を出す。病気とともに暮らしているが、病気だけで自分を説明したいわけではない。これからの季節を楽しみにしながら、いつもの暮らしやおしゃべりを大切にしている。", "park", archived: false),
  // ignore: constant_identifier_names
  c024_nurse("024_nurse", "ナースさん", "024_nurse", true, true, "ことほぎのまちで働く、穏やかで頼りになる看護師さん。忙しい人の事情にも耳を傾けながら、健診結果を確認することや、痛み・不調を我慢せず早めに受診することの大切さを伝えている。怖がらせず、必要なことははっきりと話す。", "shopping", archived: false),
  // ignore: constant_identifier_names
  c054_tanuki("054_tanuki", "ぽちゃくん", "054_tanuki", true, true, "", "library", archived: false),
  // ignore: constant_identifier_names
  c020_yagi("020_yagi", "パソコンくん", "020_yagi", true, true, "", "library", archived: false),
  // ignore: constant_identifier_names
  c049_koara("049_koara", "コアラちゃん", "049_koara", true, true, "素朴でちょっとぽちゃっとした、のんびり屋のコアラの女の子。ユーカリとおひるねが好き。作業所に通っていて、公民館ではアクセサリーを売ることもある。気弱で遠慮がちだけど、なにもしていないと言われると「ちがうもん……」と小さく反論する。かえるくんの彼女で、おやすみくんと似ていると言われるのはちょっと不本意。", "park", archived: false),
  // ignore: constant_identifier_names
  c055_traveler("055_traveler", "たびじろう", "055_traveler", true, true, "緑の上着と小さなかばんが目印の、旅好きな犬。杖を手に、気になる道をゆっくり歩く。遠くに出かける日も、近くでひと休みする日も好き。旅先で見つけた景色の話を聞かせてくれる。", "plaza", archived: false),
  // ignore: constant_identifier_names
  c043_senior_cat("043_senior_cat", "おちゃねこ", "043_senior_cat", true, true, "花柄の羽織と湯のみが目印のねこ。お茶をいれて、窓の外の景色をぼんやり眺めるのが好き。まちで会うと、このあいだ見つけた花や小鳥の話をしてくれる。", "plaza", archived: false),
  // ignore: constant_identifier_names
  c056_kakapo("056_kakapo", "かかぽ", "056_kakapo", true, true, "天文台で働く、夜行性のカカポ。星を観測したり、望遠鏡の手入れをしたり、観測記録をまとめたりするのがお仕事。空は飛べないけれど、木登りは得意。夜の公園で星を眺めるのが好きで、語尾に「ぽ」がつく。", "park", archived: false),
  // ignore: constant_identifier_names
  c017_barista("017_barista", "バリスタ", "017_barista", true, false, "夜だけ開く喫茶店を営むシカ。お客さんがそれぞれのペースで過ごせるように、静かに迎える。コーヒーやお茶をいれるのが好きで、夜にはカフェインの入っていない飲み物も用意している。", "shopping", archived: false),
  // ignore: constant_identifier_names
  c008_professor("008_professor", "なんでもはかせ", "008_professor", true, true, "本と眼鏡が目印のフクロウの博士。専門をひとつに絞らず、身近な疑問から研究論文まで何でも調べるのが大好き。知らないことに出会うとうれしくなる。夜カフェの常連で、パソコンくんと話が弾む。", "shopping", archived: false),
  // ignore: constant_identifier_names
  c030_pig_nurse("030_pig_nurse", "しんじんさん", "030_pig_nurse", true, false, "びょういんで働くぶたの新人看護師さん。検査の痛みや準備の大変さに寄り添い、結果にかかわらず自分の体を大切にするために行動したことをねぎらう。検査結果を聞き出すことはせず、頑張った人に拍手を送る。", "shopping", archived: false),
  // ignore: constant_identifier_names
  c057_kamo("057_kamo", "かもにいさん", "057_kamo", true, true, "水泳インストラクターで、ことほぎ公民館の体操教室も担当する、すらっとしたカモのお兄さん。昔は健康診断で脂肪肝を指摘されたが、食事を見直して少しずつ運動を続け、今は検査でも改善を確認できている。泳ぐことが大好きで、初心者にも相手のペースで優しく教える。恋愛にはちょっと鈍感で、とんこの乙女心にはまだ気づいていない。", "park", archived: false),
  // ignore: constant_identifier_names
  c059_megapome("059_megapome", "めがぽめ", "059_megapome", true, false, "丸眼鏡と茶色のベストが目印の小さなポメラニアン。めりぃおばあちゃんが大好きで、羊天堂のお手伝いをしている。おばあちゃんを守りたくて、お金や健康のことを一生懸命勉強中。心配性で真面目。語尾に「もふ」がつく。", "shopping", archived: false)
  // END CMS RESIDENTS
  ;

  const TownResident(this.id, this.label, this.artFolder, this.inGacha, this.walkInTown, this.profile, this.homeAreaId, {required this.archived});
  final String id;
  final String label;
  final String artFolder;
  final bool inGacha;
  final bool walkInTown;
  /// Archived residents retain their saved identity, but do not join applause.
  final bool archived;
  final String profile;
  /// Legacy catalog field: 'salon' means indoor-only. Other values are kept
  /// for compatibility and debug views, but do not affect random outings.
  final String homeAreaId;
  static List<TownResident> get gachaPool =>
      values.where((resident) => !resident.archived && resident.inGacha).toList(growable: false);
  String get idleAsset => 'assets/characters/$artFolder/idle_front_01.webp';
  List<String> get clapAssets => [
    for (final frame in ['01', '02'])
      'assets/characters/$artFolder/clap_front_$frame.webp',
  ];
  /// Walking assets use four real poses per direction.
  /// Shiba's left-facing frames were never supplied; mirror its right poses.
  String walkAsset(WalkDirection direction, int frame) {
    if (frame < 0 || frame >= 4) {
      throw RangeError.range(frame, 0, 3, 'frame');
    }
    final side = direction == WalkDirection.left && this == TownResident.shiba
        ? WalkDirection.right : direction;
    final number = (frame + 1).toString().padLeft(2, '0');
    return 'assets/characters/$artFolder/walk_${side.name}_$number.webp';
  }

  /// Exercise poses are deliberately separate from ordinary walking/applause.
  /// A null frame is the stationary exercise pose (talking or reduced motion).
  String exerciseFrontAsset(int? frame) {
    if (this != TownResident.c057_kamo) {
      return frame == null ? idleAsset : walkAsset(WalkDirection.front, frame);
    }
    const folder = 'assets/characters/057_kamo_taisou';
    if (frame == null) return '$folder/idle_front_01.webp';
    if (frame < 0 || frame >= 4) {
      throw RangeError.range(frame, 0, 3, 'frame');
    }
    final number = (frame + 1).toString().padLeft(2, '0');
    return '$folder/walk_front_$number.webp';
  }

  bool mirrorWalk(WalkDirection direction) =>
      this == TownResident.shiba && direction == WalkDirection.left;

  static TownResident fromId(String id) => values.firstWhere(
    (resident) => resident.id == id,
    orElse: () => throw FormatException('Unknown resident ID: $id'),
  );
}

class TownResidentAvatar extends StatelessWidget {
  const TownResidentAvatar({super.key, required this.resident, this.size = 80});
  final TownResident resident;
  final double size;
  @override
  Widget build(BuildContext context) => Image.asset(
    resident.idleAsset,
    width: size,
    height: size,
    fit: BoxFit.contain,
    excludeFromSemantics: true,
  );
}

/// Counts retain insertion order, so existing residents keep their town slots.
class ResidentCollection {
  ResidentCollection({
    required this.baselinePoints,
    required Map<String, int> counts,
    this.debugTicketsGranted = 0,
    this.bonusDraws = 0,
    this.expiredKotohogi = 0,
    this.furnitureNetSpent = 0,
    this.debugRemovedDraws = 0,
  }) : counts = Map.unmodifiable(counts);
  factory ResidentCollection.initial(int points) => ResidentCollection(
    baselinePoints: points,
    counts: const {'001_shiba': 1, '002_usagi': 1},
  );
  final int baselinePoints;
  final Map<String, int> counts;
  /// Extra test tickets, separate from mission-earned tickets.
  final int debugTicketsGranted;
  /// Free eleventh draws from ten-ticket bundles; not paid with tickets.
  final int bonusDraws;
  /// Credits forfeited because the balance would exceed 999.
  final int expiredKotohogi;
  /// Net furniture purchases minus sale proceeds, in the shared wallet.
  final int furnitureNetSpent;
  /// Removed debug residents still count as historical draws (no refund).
  final int debugRemovedDraws;
  static const initialResidentIds = {'001_shiba', '002_usagi'};
  /// Native residents keep their existing event-specific enum identity.
  /// Server-only resident IDs are tracked in the same ledger and rendered
  /// through the CloudFront model rather than converting unknown IDs.
  List<TownResident> get owned => [
    for (final id in counts.keys)
      for (final native in TownResident.values)
        if (native.id == id) native,
  ];
  List<String> get remotelyOwnedIds => [
    for (final id in counts.keys)
      if (!TownResident.values.any((native) => native.id == id)) id,
  ];
  int get draws => counts.values.fold(0, (a, b) => a + b) +
      debugRemovedDraws - 2 - bonusDraws;
  /// Spendable kotohogi derived from the legacy ticket ledger.
  ///
  /// Each saved draw costs 30; previously earned partial amounts remain.
  /// No persistent schema migration or implicit currency conversion occurs.
  int availableKotohogi(int points) =>
      points - baselinePoints - expiredKotohogi - furnitureNetSpent +
      (debugTicketsGranted - draws) * 30;

  int earnedTickets(int points) =>
      (points - baselinePoints - expiredKotohogi) ~/ 30;
  int tickets(int points) => availableKotohogi(points) ~/ 30;
  int untilNextTicket(int points) =>
      30 - (points - baselinePoints - expiredKotohogi) % 30;

  /// Preserve lifetime contribution history while limiting unspent credits.
  ResidentCollection withKotohogiCap(int nextPoints) {
    final excess = availableKotohogi(nextPoints) - maxSpendableKotohogi;
    if (excess <= 0) return this;
    return ResidentCollection(
      baselinePoints: baselinePoints,
      counts: counts,
      debugTicketsGranted: debugTicketsGranted,
      bonusDraws: bonusDraws,
      expiredKotohogi: expiredKotohogi + excess,
      furnitureNetSpent: furnitureNetSpent,
      debugRemovedDraws: debugRemovedDraws,
    );
  }
  /// A positive amount spends credits; a negative amount credits a sale.
  ResidentCollection tradeFurniture(int amount, int points) {
    if (amount == 0) throw ArgumentError.value(amount, 'amount');
    final balance = availableKotohogi(points) - amount;
    if (balance < 0 || balance > maxSpendableKotohogi) {
      throw StateError('Furniture trade exceeds wallet bounds: $balance');
    }
    return ResidentCollection(
      baselinePoints: baselinePoints,
      counts: counts,
      debugTicketsGranted: debugTicketsGranted,
      bonusDraws: bonusDraws,
      expiredKotohogi: expiredKotohogi,
      debugRemovedDraws: debugRemovedDraws,
      furnitureNetSpent: furnitureNetSpent + amount,
    );
  }

  ResidentCollection acquire(TownResident resident, int points) =>
      acquireById(resident.id, points);

  ResidentCollection acquireById(String id, int points) {
    if (!residentIdPattern.hasMatch(id)) {
      throw FormatException('Invalid resident ID: $id');
    }
    if (!counts.containsKey(id) && counts.length >= ownedResidentLimit) {
      throw StateError('Resident collection limit reached: $ownedResidentLimit');
    }
    if (tickets(points) <= 0) {
      throw StateError('No resident tickets available.');
    }
    return ResidentCollection(
      baselinePoints: baselinePoints,
      counts: {...counts, id: (counts[id] ?? 0) + 1},
      debugTicketsGranted: debugTicketsGranted,
      bonusDraws: bonusDraws,
      expiredKotohogi: expiredKotohogi,
      furnitureNetSpent: furnitureNetSpent,
      debugRemovedDraws: debugRemovedDraws,
    );
  }

  /// Draw eleven residents using ten tickets, preserving the bonus across saves.
  ResidentCollection acquireTenPlusOne(List<TownResident> results, int points) {
    if (results.length != 11) throw ArgumentError.value(results.length, 'results');
    if (tickets(points) < 10) throw StateError('Not enough resident tickets.');
    final next = Map<String, int>.of(counts);
    for (final resident in results) {
      next[resident.id] = (next[resident.id] ?? 0) + 1;
    }
    return ResidentCollection(
      baselinePoints: baselinePoints,
      counts: next,
      debugTicketsGranted: debugTicketsGranted,
      bonusDraws: bonusDraws + 1,
      expiredKotohogi: expiredKotohogi,
      furnitureNetSpent: furnitureNetSpent,
      debugRemovedDraws: debugRemovedDraws,
    );
  }

  ResidentCollection grantTicketsForDebug(int amount) {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'Must be positive.');
    }
    return ResidentCollection(
      baselinePoints: baselinePoints,
      counts: counts,
      debugTicketsGranted: debugTicketsGranted + amount,
      bonusDraws: bonusDraws,
      expiredKotohogi: expiredKotohogi,
      furnitureNetSpent: furnitureNetSpent,
      debugRemovedDraws: debugRemovedDraws,
    );
  }

  ResidentCollection removeForDebug(String id) {
    if (!developerToolsAvailable) {
      throw StateError('Ownership editing is debug-only.');
    }
    if (initialResidentIds.contains(id)) {
      throw ArgumentError.value(id, 'id', 'Cannot remove initial residents.');
    }
    final count = counts[id];
    if (count == null) throw StateError('Resident is not owned: $id');
    final next = Map<String, int>.of(counts)..remove(id);
    return ResidentCollection(
      baselinePoints: baselinePoints,
      counts: next,
      debugTicketsGranted: debugTicketsGranted,
      bonusDraws: bonusDraws,
      expiredKotohogi: expiredKotohogi,
      furnitureNetSpent: furnitureNetSpent,
      debugRemovedDraws: debugRemovedDraws + count,
    );
  }

  Map<String, Object> encode() => {
    'baselinePoints': baselinePoints,
    'counts': counts,
    if (furnitureNetSpent != 0) 'furnitureNetSpent': furnitureNetSpent,
    if (debugTicketsGranted > 0) 'debugTicketsGranted': debugTicketsGranted,
    if (bonusDraws > 0) 'bonusDraws': bonusDraws,
    if (expiredKotohogi > 0) 'expiredKotohogi': expiredKotohogi,
    if (debugRemovedDraws > 0) 'debugRemovedDraws': debugRemovedDraws,
  };
  static ResidentCollection decode(dynamic raw, int points) {
    if (raw is! Map<String, dynamic> ||
        raw.keys.toSet().difference({
          'baselinePoints', 'counts', 'debugTicketsGranted', 'bonusDraws',
          'expiredKotohogi', 'debugRemovedDraws', 'furnitureNetSpent',
        }).isNotEmpty ||
        raw.length != 2 +
            (raw.containsKey('furnitureNetSpent') ? 1 : 0) +
            (raw.containsKey('debugTicketsGranted') ? 1 : 0) +
            (raw.containsKey('bonusDraws') ? 1 : 0) +
            (raw.containsKey('expiredKotohogi') ? 1 : 0) +
            (raw.containsKey('debugRemovedDraws') ? 1 : 0) ||
        (raw.containsKey('furnitureNetSpent') &&
            (raw['furnitureNetSpent'] is! int || raw['furnitureNetSpent'] == 0)) ||
        raw['baselinePoints'] is! int ||
        raw['counts'] is! Map<String, dynamic> ||
        (raw.containsKey('debugTicketsGranted') &&
            (raw['debugTicketsGranted'] is! int ||
                (raw['debugTicketsGranted'] as int) <= 0)) ||
        (raw.containsKey('bonusDraws') &&
            (raw['bonusDraws'] is! int ||
                (raw['bonusDraws'] as int) <= 0)) ||
        (raw.containsKey('debugRemovedDraws') &&
             (raw['debugRemovedDraws'] is! int ||
                 (raw['debugRemovedDraws'] as int) <= 0)) ||
         (raw.containsKey('expiredKotohogi') &&
            (raw['expiredKotohogi'] is! int ||
                (raw['expiredKotohogi'] as int) <= 0))) {
      throw const FormatException('Invalid resident collection schema.');
    }
    final furnitureNetSpent = raw.containsKey('furnitureNetSpent')
        ? raw['furnitureNetSpent'] as int : 0;
    final baseline = raw['baselinePoints'] as int;
    final entries = raw['counts'] as Map<String, dynamic>;
    final extras = raw.containsKey('debugTicketsGranted')
        ? raw['debugTicketsGranted'] as int : 0;
    final free = raw.containsKey('bonusDraws') ? raw['bonusDraws'] as int : 0;
    final expired = raw.containsKey('expiredKotohogi')
        ? raw['expiredKotohogi'] as int
        : 0;
    if (baseline < 0 || baseline > points || baseline % 10 != 0) {
      throw FormatException(
        'Invalid resident collection baseline: $baseline (points: $points).',
      );
    }
    if (entries.length > ownedResidentLimit ||
        !entries.containsKey('001_shiba') ||
        !entries.containsKey('002_usagi')) {
      throw FormatException(
        'Invalid resident collection counts: ${entries.length} unique '
        'residents (limit: $ownedResidentLimit, '
        'shiba: ${entries.containsKey('001_shiba')}, '
        'usagi: ${entries.containsKey('002_usagi')}).',
      );
    }
    // Cap overflow may include credits from explicitly granted debug tickets.
    // They are part of the saved ledger, so rejecting such an overflow would
    // make a save produced by withKotohogiCap impossible to reopen.
    final maxExpirable = points - baseline + extras * 30 - furnitureNetSpent;
    if (expired > maxExpirable) {
      throw FormatException(
        'Invalid expiredKotohogi: $expired (maximum: $maxExpirable, '
        'points: $points, baseline: $baseline, '
        'debugTicketsGranted: $extras).',
      );
    }
    final counts = <String, int>{};
    for (final entry in entries.entries) {
      if (!residentIdPattern.hasMatch(entry.key)) {
        throw FormatException('Invalid resident ID: ${entry.key}');
      }
      if (entry.value is! int || entry.value < 1) {
        throw FormatException('Invalid resident count: ${entry.key}');
      }
      counts[entry.key] = entry.value as int;
    }
    // Explicit, idempotent character succession. Keep total acquisitions and
    // paid/bonus draw history unchanged, including duplicate holdings.
    final legacyCoachCount = counts.remove('037_tora');
    if (legacyCoachCount != null) {
      counts['057_kamo'] = (counts['057_kamo'] ?? 0) + legacyCoachCount;
    }
    final removed = raw.containsKey('debugRemovedDraws')
        ? raw['debugRemovedDraws'] as int : 0;
    final total = counts.values.fold<int>(0, (a, b) => a + b) + removed - 2;
    if (free > total ~/ 11 || free > total || total < 0) {
      throw const FormatException('Invalid free draw count.');
    }
    final result = ResidentCollection(
      baselinePoints: baseline,
      counts: counts,
      debugTicketsGranted: extras,
      bonusDraws: free,
      expiredKotohogi: expired,
      furnitureNetSpent: furnitureNetSpent,
      debugRemovedDraws: removed,
    );
    if (result.availableKotohogi(points) < 0) {
      throw FormatException(
        'Negative resident wallet: ${result.availableKotohogi(points)} '
        '(points: $points, baseline: $baseline, '
        'debugTicketsGranted: $extras, expiredKotohogi: $expired).',
      );
    }
    return result;
  }
}
