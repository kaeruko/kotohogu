import 'remote_furniture.dart';

const _outdoorFloorTiles = <String, String>{
  'grass_clover_01': 'クローバーの草地',
  'grass_clover_02': 'クローバーのじゅうたん',
  'grass_flower_01': '白い花の草地',
  'grass_flower_02': '小花の草地',
  'grass_leaf_01': '若葉の草地',
  'moss_sprout_01': '双葉と苔',
  'soil_autumn_01': '紅葉の地面',
  'soil_autumn_02': '秋の落ち葉',
  'soil_forest_01': '森の林床',
  'soil_pebble_01': '小石の土',
  'soil_pebble_02': '石ころの道',
  'soil_plain_01': '明るい土',
  'soil_sprout_01': '双葉の庭',
  ..._waterFloorTiles,
  ..._islandFloorTiles,
};

// Water surfaces, cut from the 4x6 water sheets: the muted set and the
// vivid v1 set. Files live in assets/room/floors/ like the other tiles.
const _waterFloorTiles = <String, String>{
  'water_boat_01': 'ボートの池',
  'water_bubbles_01': '泡の水面',
  'water_clover_01': 'クローバーの池',
  'water_deep_01': '深い水面',
  'water_duckweed_01': '浮き草の池',
  'water_fall_01': '滝の池',
  'water_fish_01': '小魚の池',
  'water_frog_01': 'カエルの池',
  'water_leaves_01': '落ち葉の池',
  'water_lotus_01': '蓮の葉の池',
  'water_lotus_bud_01': 'ハスのつぼみの池',
  'water_mist_01': '朝もやの池',
  'water_moss_01': '苔の浅瀬',
  'water_pebble_01': '小石の浅瀬',
  'water_pebble_plants_01': '小石と水草の池',
  'water_petals_01': '桜の花びらの池',
  'water_petals_02': '花びらの水面',
  'water_plants_01': '水草の池',
  'water_rain_01': '雨の水面',
  'water_reeds_01': '葦の池',
  'water_ripples_01': 'さざなみの水面',
  'water_stepping_stones_01': '飛び石の池',
  'water_v1_boat_01': '小舟の池',
  'water_v1_bubbles_01': '泡だちの水面',
  'water_v1_deep_01': '深い青の水面',
  'water_v1_duckweed_01': '浮き草のじゅうたん',
  'water_v1_fall_01': '滝つぼの池',
  'water_v1_frog_01': 'カエルさんの池',
  'water_v1_goldfish_01': '金魚の池',
  'water_v1_koi_01': '錦鯉の池',
  'water_v1_leaves_01': '紅葉の池',
  'water_v1_lily_01': '蓮の葉の水面',
  'water_v1_lotus_01': '大きなハスの池',
  'water_v1_lotus_white_01': '白いハスの池',
  'water_v1_mist_01': 'もやの水面',
  'water_v1_moon_01': '月夜の池',
  'water_v1_petals_01': '桜の花の池',
  'water_v1_plants_01': '水草のしげみ',
  'water_v1_rain_01': '雨だれの水面',
  'water_v1_reeds_01': '葦の茂みの池',
  'water_v1_reeds_lily_01': '葦と蓮の葉の池',
  'water_v1_ripples_01': 'きらめくさざなみ',
  'water_v1_shallows_01': 'きらめく浅瀬',
  'water_v1_stepping_stones_01': '飛び石の小道',
  'water_v1_stream_01': 'せせらぎの浅瀬',
  'water_v1_sunset_01': '夕焼けの池',
  'water_waves_01': 'さざ波の水面',
};

// Square felt island floor tiles in assets/room/patterns/island/.
const _islandFloorTiles = <String, String>{
  'island_felt_autumn_leaves': '島の落ち葉',
  'island_felt_blue_waves': '島の波',
  'island_felt_clover': '島のクローバー',
  'island_felt_cobblestone': '丸石の道',
  'island_felt_meadow': '島の花畑',
  'island_felt_wood_planks': '島の木の床',
  'island_felt_yellow_checker': '黄色のチェック',
  'island_felt_yellow_sand': '黄色い広場',
};

const _islandWallpapers = <String, String>{
  'island_felt_smiling_tulips': 'にっこりチューリップの壁紙',
  'island_felt_starry_island': '島の星空',
  'island_felt_sunny_cabin': '島のおうちの壁',
  'island_felt_tree_interior': '物知りの木の中',
  'island_felt_volcano_tulips': '火山とチューリップ',
};

const _indoorFloorTiles = <String, String>{
  'wood_floor_01': 'はちみつ色の木の床',
  'wood_floor_02': '茶色の木の床',
  'wood_floor_03': '白木の床',
  'tatami_01': '縁なし畳',
  'tatami_02': '縁付き畳',
  'woven_floor_01': '織物の床',
};

// 6x4の夜の森シートから切り出した壁紙。assets/room/wallpapers/ に置く。
const _nightWallpapers = <String, String>{
  'night_bamboo_panda_01': '竹とパンダ',
  'night_blue_mushroom_01': '青いきのこ',
  'night_blue_mushroom_02': '青いきのこの群れ',
  'night_branch_lantern_01': '枝のランタン',
  'night_clover_mushroom_01': 'クローバーときのこ',
  'night_crescent_01': '三日月',
  'night_crescent_vine_01': '三日月とつる花',
  'night_dark_leaves_01': '夜の葉っぱ',
  'night_fern_01': 'シダ',
  'night_forest_flowers_01': '森の花',
  'night_full_moon_01': '満月',
  'night_green_canopy_01': '緑の木々',
  'night_green_canopy_02': '緑の茂み',
  'night_hanging_lights_01': '吊るし灯り',
  'night_leaf_panda_01': '葉っぱとパンダ',
  'night_leaves_flower_01': '葉と白い花',
  'night_moon_pond_01': '月と池',
  'night_mushroom_lantern_01': 'きのことランタン',
  'night_owl_branch_01': '枝のフクロウ',
  'night_owl_fern_01': 'フクロウとシダ',
  'night_red_panda_01': 'レッサーパンダ',
  'night_red_panda_02': 'まるまるレッサーパンダ',
  'night_star_jar_01': '星のびん',
  'night_star_sprout_01': '星空と双葉',
};

// Compact woodland decorations have their own footprints. Dimensions are
// fractions of scene width before the common furniture scale is applied.
const _woodlandSizes = <String, ({double width, double height})>{
  'woodland_twisted_tree': (width: .32, height: .35),
  'woodland_deciduous_tree': (width: .27, height: .35),
  'woodland_cherry_tree': (width: .30, height: .35),
  'woodland_sapling': (width: .16, height: .29),
  'woodland_conifer': (width: .19, height: .35),
  'woodland_lantern_tree': (width: .27, height: .35),
  'woodland_hydrangea': (width: .22, height: .15),
  'woodland_camellia': (width: .19, height: .15),
  'woodland_fern_shrub': (width: .23, height: .15),
  'woodland_flowering_shrub': (width: .20, height: .15),
  'woodland_bamboo': (width: .23, height: .21),
  'woodland_hedge': (width: .26, height: .13),
  'woodland_fern': (width: .19, height: .14),
  'woodland_hosta': (width: .17, height: .13),
  'woodland_lily_of_the_valley': (width: .15, height: .15),
  'woodland_bellflower': (width: .15, height: .16),
  'woodland_silver_grass': (width: .17, height: .17),
  'woodland_cattails': (width: .14, height: .18),
  'woodland_moss_tuft': (width: .16, height: .09),
  'woodland_ivy': (width: .16, height: .20),
  'woodland_glowing_mushrooms': (width: .17, height: .16),
  'woodland_mossy_boulders': (width: .25, height: .14),
  'woodland_petal_rock': (width: .20, height: .11),
  'woodland_flower_rock': (width: .20, height: .15),
  'woodland_firefly_jar': (width: .11, height: .17),
  'woodland_post_lantern': (width: .15, height: .21),
  'woodland_rock_lantern': (width: .20, height: .18),
  'woodland_branch_lights': (width: .27, height: .16),
  'woodland_bat_branch': (width: .23, height: .14),
  'woodland_tree_stump': (width: .20, height: .15),
  'woodland_hollow_log': (width: .25, height: .14),
  'woodland_owl_rock': (width: .19, height: .19),
  'woodland_wooden_perch': (width: .23, height: .18),
};

// Felt island decoration footprints, in fractions of scene width.
const _islandSizes = <String, ({double width, double height})>{
  'island_felt_bear_cushion': (width: .17, height: .16),
  'island_felt_blue_hammock': (width: .39, height: .24),
  'island_felt_cat_cushion': (width: .17, height: .15),
  'island_felt_cloud_bookshelf': (width: .29, height: .32),
  'island_felt_cloud_rug': (width: .40, height: .24),
  'island_felt_color_drawers': (width: .24, height: .29),
  'island_felt_director_chair': (width: .17, height: .24),
  'island_felt_flower_bed': (width: .38, height: .28),
  'island_felt_flower_table': (width: .28, height: .20),
  'island_felt_log_table': (width: .26, height: .15),
  'island_felt_mushroom_stool': (width: .17, height: .20),
  'island_felt_patchwork_cushion': (width: .17, height: .16),
  'island_felt_puppet_stage': (width: .48, height: .36),
  'island_felt_rabbit_cushion': (width: .17, height: .20),
  'island_felt_round_house': (width: .45, height: .35),
  'island_felt_star_lamp': (width: .17, height: .24),
  'island_felt_striped_parasol': (width: .23, height: .30),
  'island_felt_striped_stool': (width: .17, height: .19),
  'island_felt_stump_stage': (width: .39, height: .28),
  'island_felt_stump_stool': (width: .16, height: .13),
  'island_felt_windmill': (width: .29, height: .38),
  'island_felt_yellow_bench': (width: .25, height: .16),
  'island_felt_balloons': (width: .15, height: .23),
  'island_felt_block_tower': (width: .17, height: .17),
  'island_felt_blue_bird': (width: .12, height: .12),
  'island_felt_book_stack': (width: .17, height: .13),
  'island_felt_chalkboard': (width: .21, height: .20),
  'island_felt_cloud_tv': (width: .20, height: .18),
  'island_felt_flag_garland': (width: .34, height: .13),
  'island_felt_flower_garland': (width: .34, height: .12),
  'island_felt_gift_box': (width: .15, height: .16),
  'island_felt_gumball_machine': (width: .14, height: .21),
  'island_felt_hot_air_balloon': (width: .17, height: .27),
  'island_felt_mole': (width: .13, height: .12),
  'island_felt_moon_mobile': (width: .21, height: .27),
  'island_felt_pinwheel': (width: .14, height: .22),
  'island_felt_rainbow_cloud': (width: .29, height: .19),
  'island_felt_red_radio': (width: .17, height: .13),
  'island_felt_retro_tv': (width: .19, height: .20),
  'island_felt_round_window': (width: .29, height: .29),
  'island_felt_sun_tapestry': (width: .22, height: .25),
  'island_felt_telescope': (width: .19, height: .22),
  'island_felt_toy_basket': (width: .23, height: .20),
  'island_felt_toy_drum': (width: .18, height: .16),
  'island_felt_toy_tambourine': (width: .17, height: .14),
  'island_felt_toy_telescope': (width: .18, height: .19),
  'island_felt_toy_train': (width: .30, height: .13),
  'island_felt_white_rabbit': (width: .13, height: .17),
  'island_felt_wood_sign': (width: .22, height: .19),
  'island_felt_xylophone': (width: .22, height: .14),
  'island_felt_yellow_butterfly': (width: .13, height: .12),
  'island_felt_blue_felt_flower': (width: .12, height: .20),
  'island_felt_flower_box': (width: .25, height: .14),
  'island_felt_flower_pot_leaves': (width: .16, height: .19),
  'island_felt_grassy_stump': (width: .18, height: .15),
  'island_felt_green_shrub': (width: .20, height: .13),
  'island_felt_pink_flower_pot': (width: .17, height: .21),
  'island_felt_red_felt_flower': (width: .12, height: .20),
  'island_felt_red_mushrooms': (width: .14, height: .15),
  'island_felt_rounded_rocks': (width: .18, height: .12),
  'island_felt_smiling_azalea': (width: .21, height: .15),
  'island_felt_smiling_daisies': (width: .17, height: .15),
  'island_felt_smiling_tulip': (width: .12, height: .19),
  'island_felt_storybook_tree': (width: .44, height: .40),
  'island_felt_tulip_pair': (width: .17, height: .18),
  'island_felt_yellow_felt_flower': (width: .12, height: .20),
};

// Madoromi forest sprites use the original artwork aspect ratios and
// footprints measured against the 1024 × 1536 showroom layout.
const _madoromiSizes = <String, ({double width, double height})>{
  'madoromi_daisies': (width: 0.164795, height: 0.117382),
  'madoromi_fern_rock': (width: 0.281982, height: 0.217529),
  'madoromi_firefly_jar': (width: 0.114746, height: 0.158216),
  'madoromi_firefly_stump': (width: 0.202637, height: 0.195187),
  'madoromi_hammock': (width: 0.454102, height: 0.304615),
  'madoromi_hibiscus': (width: 0.239258, height: 0.172732),
  'madoromi_leaf_cushion': (width: 0.291748, height: 0.159298),
  'madoromi_log_bed': (width: 0.495605, height: 0.369309),
  'madoromi_pond': (width: 0.493164, height: 0.320370),
  'madoromi_round_tree': (width: 0.263672, height: 0.278398),
  'madoromi_sloth': (width: 0.161133, height: 0.146822),
  'madoromi_sloth_tree': (width: 0.485840, height: 0.512263),
  'madoromi_stepping_stone': (width: 0.164795, height: 0.082177),
  'madoromi_stump': (width: 0.201416, height: 0.115233),
  'madoromi_tree': (width: 0.485840, height: 0.485840),
};

// Artwork centers and footprints on the original 1024 x 1536 clearing.
// The first copy gets its own spot when added to the moonlit background.
const moonlitFurniture = <String, ({
  RoomSlot slot, double x, double y, double width, double height,
})>{
  'moonlit_hammock': (
    slot: RoomSlot.bed, x: 617 / 1024, y: 340 / 1536,
    width: 694 / 1024, height: 694 * 352 / (944 * 1024),
  ),
  'moonlit_nook': (
    slot: RoomSlot.house, x: 218 / 1024, y: 531 / 1536,
    width: 216 / 1024, height: 216 * 296 / (390 * 1024),
  ),
  'moonlit_desk': (
    slot: RoomSlot.table, x: 752 / 1024, y: 782 / 1536,
    width: 329 / 1024, height: 329 * 358 / (482 * 1024),
  ),
  'moonlit_door': (
    slot: RoomSlot.house, x: 211 / 1024, y: 1021 / 1536,
    width: 186 / 1024, height: 186 * 334 / (359 * 1024),
  ),
  'moonlit_log': (
    slot: RoomSlot.bed, x: 179 / 1024, y: 1310 / 1536,
    width: 269 / 1024, height: 269 * 297 / (519 * 1024),
  ),
  'moonlit_mushrooms': (
    slot: RoomSlot.plants, x: 86 / 1024, y: 586 / 1536,
    width: 95 / 1024, height: 95 * 170 / (157 * 1024),
  ),
  'moonlit_cushion': (
    slot: RoomSlot.pillow, x: 818 / 1024, y: 912 / 1536,
    width: 126 / 1024, height: 126 * 139 / (263 * 1024),
  ),
  'moonlit_jar': (
    slot: RoomSlot.light, x: 714 / 1024, y: 1342 / 1536,
    width: 70 / 1024, height: 70 * 214 / (126 * 1024),
  ),
};

enum RoomStyle {
  forest('夜の森'),
  sunlit('無地'),
  madoromi('まどろみの森'),
  moonlit('月夜の段々森');

  const RoomStyle(this.label);
  final String label;

  Iterable<RoomSlot> get slots => RoomSlot.values.where((s) => s.preset && s.style == this);
}

/// Positions are fractions of the full scene. Original artwork sizes are
/// fractions of its width; placementSizeFor adapts them to the tall room.
/// The first choice is the initial decoration for each slot.
enum RoomSlot {
  house('おうち', .45, .39, .79, .40, {
    'tree_house': '大木の家',
    'rock_house': '岩の家',
    'island_felt_puppet_stage': '人形劇の舞台',
    'island_felt_round_house': '丸い島のおうち',
    'island_felt_stump_stage': '切り株のステージ',
    'island_felt_windmill': '風車のおうち',
    'moonlit_door': '灯りのともる木の扉',
    'moonlit_nook': '木のうろの寝室',
  }),
  floor('床', .5, .75, 1, .5, {
    'moss': '苔のじゅうたん',
    'fallen_leaves': '落ち葉',
    'stone_path': '石畳',
    ..._outdoorFloorTiles,
  }),
  wall('壁紙', .5, .24, 1, .48, {
    'flower_wall': '小花柄',
    'panel_wall': '板張り',
    'brick_wall': '白れんが',
    'leaf_wall': '若葉柄',
    ..._nightWallpapers,
    ..._islandWallpapers,
  }, style: RoomStyle.sunlit),
  bed('寝床', .31, .72, .48, .29, {
    'hammock': 'ハンモック',
    'log_bed': '丸太の寝床',
    'nest_bed': '巣のベッド',
    'island_felt_blue_hammock': '青いハンモック',
    'island_felt_flower_bed': 'お花のベッド',
    'madoromi_log_bed': '苔のお昼寝小屋',
    'madoromi_hammock': '葉っぱのハンモック',
    'moonlit_log': '苔むした丸太のベッド',
    'moonlit_hammock': '月夜の葉っぱハンモック',
  }),
  light('照明', .84, .59, .18, .28, {
    'standing_lamp': '森の街灯',
    'star_jar': '星のびん',
    'woodland_firefly_jar': '蛍のびん',
    'woodland_post_lantern': '森の灯籠',
    'woodland_rock_lantern': '岩の灯籠',
    'island_felt_star_lamp': '星のランプ',
    'madoromi_firefly_stump': '蛍びんの切り株',
    'madoromi_firefly_jar': 'まどろみの蛍びん',
    'moonlit_jar': '月夜の蛍びん',
  }),
  seat('椅子', .71, .79, .29, .2, {
    'stump': '切り株',
    'leaf_seat': '葉の座布団',
    'check_cushion': 'クッション',
    'woodland_tree_stump': '森の切り株',
    'island_felt_director_chair': 'しましまの椅子',
    'island_felt_mushroom_stool': 'きのこの椅子',
    'island_felt_striped_stool': 'しましまスツール',
    'island_felt_stump_stool': '切り株の椅子',
    'island_felt_yellow_bench': '黄色いベンチ',
    'madoromi_stump': 'まどろみの切り株',
  }),
  plants('草花', .13, .56, .23, .2, {
    'mushrooms': '光るきのこ',
    'fern': 'シダ',
    'potted_plant': '鉢植え',
    'woodland_fern': '森のシダ',
    'woodland_hosta': 'ギボウシ',
    'woodland_lily_of_the_valley': 'すずらん',
    'woodland_bellflower': '釣鐘草',
    'woodland_silver_grass': 'すすき',
    'woodland_cattails': 'ガマ',
    'woodland_moss_tuft': '苔の茂み',
    'woodland_ivy': 'つたの葉',
    'woodland_glowing_mushrooms': '青く光るきのこ',
    'island_felt_blue_felt_flower': '青いフェルトの花',
    'island_felt_flower_pot_leaves': '葉っぱの鉢植え',
    'island_felt_pink_flower_pot': '桃色のお花の鉢',
    'island_felt_red_felt_flower': '赤いフェルトの花',
    'island_felt_red_mushrooms': '赤いきのこ',
    'island_felt_smiling_daisies': 'にっこり白い花',
    'island_felt_smiling_tulip': 'にっこりチューリップ',
    'island_felt_tulip_pair': '仲良しチューリップ',
    'island_felt_yellow_felt_flower': '黄色いフェルトの花',
    'madoromi_daisies': '森の白い花',
    'moonlit_mushrooms': '月光きのこ',
  }),
  trees('樹木', .25, .46, .28, .35, {
    'woodland_twisted_tree': '曲がり木',
    'woodland_deciduous_tree': '森の木',
    'woodland_cherry_tree': '夜桜',
    'woodland_sapling': '若木',
    'woodland_conifer': '針葉樹',
    'woodland_lantern_tree': '灯りの木',
    'island_felt_storybook_tree': '物知りの木',
    'madoromi_tree': 'おやすみくんの大木',
    'madoromi_sloth_tree': 'おやすみくんの昼寝の木',
    'madoromi_round_tree': 'まどろみの小さな木',
  }, preset: false),
  shrubs('低木', .25, .65, .22, .15, {
    'woodland_hydrangea': 'あじさい',
    'woodland_camellia': '椿',
    'woodland_fern_shrub': 'シダの茂み',
    'woodland_flowering_shrub': '白い花の茂み',
    'woodland_bamboo': '竹の茂み',
    'woodland_hedge': '生け垣',
    'island_felt_flower_box': 'にぎやかな花壇',
    'island_felt_green_shrub': '緑の茂み',
    'island_felt_smiling_azalea': 'にっこりツツジ',
    'madoromi_hibiscus': 'ハイビスカス',
  }, preset: false),
  ornament('小物', .46, .88, .17, .16, {
    'owl_statue': 'ふくろう',
    'moon_books': '月の本',
    'single_leaf': '一枚の葉',
    'woodland_hollow_log': 'うろのある倒木',
    'woodland_owl_rock': '岩のフクロウ',
    'woodland_wooden_perch': '木の止まり木',
    'island_felt_striped_parasol': 'しましまパラソル',
    'island_felt_balloons': '風船の束',
    'island_felt_blue_bird': '青い小鳥',
    'island_felt_cloud_tv': '雲のテレビ',
    'island_felt_gift_box': 'プレゼント',
    'island_felt_gumball_machine': 'ガムボールマシン',
    'island_felt_mole': 'もぐらの置物',
    'island_felt_pinwheel': 'かざぐるま',
    'island_felt_retro_tv': 'レトロテレビ',
    'island_felt_wood_sign': '木の看板',
    'island_felt_yellow_butterfly': '黄色いちょうちょ',
  }),
  branch('枝飾り', .22, .115, .35, .22, {
    'hanging_lights': '枝の灯り',
    'woodland_branch_lights': '三つの吊り灯',
    'woodland_bat_branch': 'コウモリの枝',
  }),
  rocks('岩', .85, .92, .26, .16, {
    'moss_rocks': '苔むした岩',
    'woodland_mossy_boulders': '森の苔岩',
    'woodland_petal_rock': '花びらの岩',
    'woodland_flower_rock': '花の咲く岩',
    'island_felt_grassy_stump': '草の生えた切り株',
    'island_felt_rounded_rocks': '丸い岩',
    'madoromi_stepping_stone': '森の飛び石',
    'madoromi_pond': '睡蓮の池',
    'madoromi_fern_rock': 'シダと苔岩',
  }),
  indoorFloor('床', .5, .74, 1, .52, {
    'pine_floor': '木の床',
    'herringbone_floor': '寄せ木',
    'stone_floor': '石の床',
    'tatami': 'たたみ',
    ..._indoorFloorTiles,
  }, style: RoomStyle.sunlit),
  sofa('椅子', .325, .49, .46, .33, {
    'bear_sofa': 'くまのソファ',
    'gingham_chair': 'チェックの椅子',
  }, style: RoomStyle.sunlit),
  indoorBed('寝床', .755, .735, .47, .36, {
    'flower_bed': '花柄ベッド',
  }, style: RoomStyle.sunlit),
  table('テーブル', .405, .69, .27, .26, {
    'tea_table': 'お茶のテーブル',
    'moonlit_desk': 'ふくろうの読書机',
    'island_felt_flower_table': 'お花のテーブル',
    'island_felt_log_table': '丸太のテーブル',
  }, style: RoomStyle.sunlit),
  rug('ラグ', .49, .82, .55, .28, {
    'paw_rug': '肉球ラグ',
    'leaf_rug': '木の葉ラグ',
    'island_felt_cloud_rug': '雲のラグ',
  }, style: RoomStyle.sunlit),
  storage('収納', .79, .421, .3, .39, {
    'ivy_bookcase': 'つたの本棚',
    'flower_chest': '花のたんす',
    'island_felt_cloud_bookshelf': '雲の本棚',
    'island_felt_color_drawers': 'カラフルなたんす',
    'island_felt_toy_basket': 'おもちゃかご',
  }, style: RoomStyle.sunlit),
  window('窓', .39, .195, .33, .31, {
    'curtain_window': 'カーテンの窓',
    'island_felt_round_window': '丸い窓',
  }, style: RoomStyle.sunlit),
  wallArt('壁飾り', .795, .135, .33, .215, {
    'bear_shelf': 'くまの飾り棚',
    'meadow_picture': '花畑の絵',
    'island_felt_flag_garland': '三角旗のガーランド',
    'island_felt_flower_garland': '花のガーランド',
    'island_felt_hot_air_balloon': '気球の飾り',
    'island_felt_moon_mobile': '月のモビール',
    'island_felt_rainbow_cloud': '虹と雲',
    'island_felt_sun_tapestry': '太陽のタペストリー',
  }, style: RoomStyle.sunlit),
  lamp('照明', .1, .376, .15, .30, {
    'cream_lamp': '木のランプ',
  }, style: RoomStyle.sunlit),
  greenery('植物', .114, .72, .215, .29, {
    'monstera': 'モンステラ',
  }, style: RoomStyle.sunlit),
  plush('ぬいぐるみ', .536, .86, .17, .20, {
    'teddy': 'くま',
    'bunny': 'うさぎ',
    'penguin': 'ペンギン',
    'island_felt_white_rabbit': '白いうさぎの置物',
    'madoromi_sloth': 'ぶらさがりおやすみくん',
  }, style: RoomStyle.sunlit),
  pillow('クッション', .285, .87, .215, .18, {
    'flower_pillow': 'お花',
    'bear_pillow': 'くまの顔',
    'pink_pillow': '桃色チェック',
    'island_felt_bear_cushion': 'くまのクッション',
    'island_felt_cat_cushion': 'ねこのクッション',
    'island_felt_patchwork_cushion': 'パッチワークのクッション',
    'island_felt_rabbit_cushion': 'うさぎのクッション',
    'madoromi_leaf_cushion': '葉っぱクッション',
    'moonlit_cushion': '月夜の葉っぱ座布団',
  }, style: RoomStyle.sunlit),
  food('食べ物・食器', .55, .72, .20, .18, {}, preset: false),
  hobby('趣味・本', .60, .75, .20, .20, {
    'island_felt_block_tower': '積み木',
    'island_felt_book_stack': '絵本の束',
    'island_felt_chalkboard': '黒板',
    'island_felt_red_radio': '赤いラジオ',
    'island_felt_telescope': '望遠鏡',
    'island_felt_toy_drum': 'おもちゃの太鼓',
    'island_felt_toy_tambourine': 'タンバリン',
    'island_felt_toy_telescope': 'おもちゃの望遠鏡',
    'island_felt_toy_train': 'おもちゃの汽車',
    'island_felt_xylophone': '木琴',
  }, preset: false),
  fabric('布・衣類', .45, .75, .28, .24, {}, preset: false);

  const RoomSlot(
    this.label,
    this.x,
    this.y,
    this.width,
    this.height,
    this.items, {
    this.style = RoomStyle.forest,
    this.preset = true,
  });
  final bool preset;
  final RoomStyle style;
  bool get fixed => this == floor || this == indoorFloor || this == wall;
  final String label;
  final double x, y, width, height;
  final Map<String, String> items;

  // Legacy slots remain readable, but the editor uses one category per kind.
  RoomSlot get category => switch (this) {
    indoorFloor => floor,
    indoorBed => bed,
    sofa => seat,
    lamp => light,
    greenery => plants,
    _ => this,
  };

  static Iterable<RoomSlot> get shared =>
      values.where((slot) => slot.category == slot);

  Map<String, String> get roseItems => switch (category) {
    RoomSlot.seat => {
      'rose_sofa': 'バラのソファ',
      'rose_armchair': 'バラの椅子',
    },
    RoomSlot.table => {
      'hydrangea_table': 'あじさいのテーブル',
      'lace_nightstand': 'レースのサイドテーブル',
    },
    RoomSlot.storage => {
      'rose_bookcase': 'バラの本棚',
    },
    RoomSlot.window => {
      'ribbon_window': 'リボンの窓',
    },
    RoomSlot.wallArt => {
      'grandma_portrait': 'おばあちゃんの肖像画',
    },
    RoomSlot.bed => {
      'pink_pet_bed': '桃色のペットベッド',
    },
    RoomSlot.fabric => {
      'rose_blanket': 'バラの毛布',
      'gingham_blanket': 'チェックの毛布',
      'floral_bedding': '花柄の寝具',
      'flower_apron': '花柄エプロン',
      'straw_hat': '麦わら帽子',
      'lace_parasol': 'レースの日傘',
    },
    RoomSlot.food => {
      'berry_pudding_large': '大きなベリープリン',
      'berry_pudding_small': '小さなベリープリン',
      'orange_jelly': 'オレンジゼリー',
      'vegetable_basket': '野菜かご',
      'fish_basket': '魚かご',
      'paw_cookies': '肉球クッキー',
      'meal_tray': 'お食事トレー',
      'stew_pot': 'シチュー鍋',
      'rose_tea_set': 'バラのティーセット',
      'flower_tea_set': '花のティーセット',
      'hydrangea_pitcher': 'あじさいの水差し',
    },
    RoomSlot.hobby => {
      'insect_net': '虫取り網',
      'white_yarn_basket': '白い毛糸かご',
      'pastel_yarn_basket': 'パステルの毛糸かご',
      'stacked_books': '積んだ本',
      'open_book': '開いた本',
      'nisa_notebook': 'NISAノート',
      'economics_book': '経済の本',
      'savings_memo': '貯金メモ',
    },
    RoomSlot.ornament => {
      'rose_piggy_bank': 'バラの貯金箱',
      'pink_piggy_bank': '桃色の貯金箱',
      'coins': 'コイン',
      'coin_jar': 'コインのびん',
      'paw_purse': '肉球のお財布',
    },
    _ => const {},
  };

  Map<String, String> get choices => {
    for (final slot in values)
      if (slot.category == category) ...slot.items,
    // Keep the previously shared toys and ornaments selectable.
    if (category == ornament) ...plush.items,
    if (category == plush) ...ornament.items,
    ...roseItems,
    // Furniture published through the CDN, if any has loaded.
    ...?RemoteFurnitureCatalog.current?.labelsFor(category),
  };

  /// Every furniture id shipped in the app. Remote ids are not in here;
  /// they are validated against the published catalog instead.
  static final Set<String> bundledItemIds = {
    for (final slot in values) ...slot.items.keys,
    for (final slot in values) ...slot.roseItems.keys,
  };

  static bool isBundledItem(String item) => bundledItemIds.contains(item);

  // The original forest swatches have transparent margins and rounded corners.
  static bool isLegacyForestFloor(String? item) =>
      item == 'moss' || item == 'fallen_leaves' || item == 'stone_path';

  static bool isTiledFloor(String? item) =>
      floor.items.containsKey(item) ||
      indoorFloor.items.containsKey(item) ||
      (item != null &&
          RemoteFurnitureCatalog.current?.item(item)?.slot == floor);

  // The older PNG swatches keep their original IDs and asset paths, but
  // are now stampable just like the native square WebP textures.
  static bool isNativeFloorTile(String? item) =>
      _outdoorFloorTiles.containsKey(item) ||
      _indoorFloorTiles.containsKey(item) ||
      (item != null &&
          (RemoteFurnitureCatalog.current?.item(item)?.tiled ?? false));

  static bool isNightWallpaper(String? item) =>
      _nightWallpapers.containsKey(item) ||
      _islandWallpapers.containsKey(item) ||
      (item != null &&
          RemoteFurnitureCatalog.current?.item(item)?.slot == RoomSlot.wall);

  // Folder membership follows the source assets, not their placement slots.
  static const _islandFurniture = <String>{
    'island_felt_bear_cushion',
    'island_felt_blue_hammock',
    'island_felt_cat_cushion',
    'island_felt_cloud_bookshelf',
    'island_felt_cloud_rug',
    'island_felt_color_drawers',
    'island_felt_director_chair',
    'island_felt_flower_bed',
    'island_felt_flower_table',
    'island_felt_log_table',
    'island_felt_mushroom_stool',
    'island_felt_patchwork_cushion',
    'island_felt_puppet_stage',
    'island_felt_rabbit_cushion',
    'island_felt_round_house',
    'island_felt_star_lamp',
    'island_felt_striped_parasol',
    'island_felt_striped_stool',
    'island_felt_stump_stage',
    'island_felt_stump_stool',
    'island_felt_windmill',
    'island_felt_yellow_bench',
  };
  static const _islandNature = <String>{
    'island_felt_blue_felt_flower',
    'island_felt_flower_box',
    'island_felt_flower_pot_leaves',
    'island_felt_grassy_stump',
    'island_felt_green_shrub',
    'island_felt_pink_flower_pot',
    'island_felt_red_felt_flower',
    'island_felt_red_mushrooms',
    'island_felt_rounded_rocks',
    'island_felt_smiling_azalea',
    'island_felt_smiling_daisies',
    'island_felt_smiling_tulip',
    'island_felt_storybook_tree',
    'island_felt_tulip_pair',
    'island_felt_yellow_felt_flower',
  };
  static const _islandItems = <String>{
    'island_felt_balloons',
    'island_felt_block_tower',
    'island_felt_blue_bird',
    'island_felt_book_stack',
    'island_felt_chalkboard',
    'island_felt_cloud_tv',
    'island_felt_flag_garland',
    'island_felt_flower_garland',
    'island_felt_gift_box',
    'island_felt_gumball_machine',
    'island_felt_hot_air_balloon',
    'island_felt_mole',
    'island_felt_moon_mobile',
    'island_felt_pinwheel',
    'island_felt_rainbow_cloud',
    'island_felt_red_radio',
    'island_felt_retro_tv',
    'island_felt_round_window',
    'island_felt_sun_tapestry',
    'island_felt_telescope',
    'island_felt_toy_basket',
    'island_felt_toy_drum',
    'island_felt_toy_tambourine',
    'island_felt_toy_telescope',
    'island_felt_toy_train',
    'island_felt_white_rabbit',
    'island_felt_wood_sign',
    'island_felt_xylophone',
    'island_felt_yellow_butterfly',
  };
  static const _islandPatterns = <String>{
    'island_felt_autumn_leaves',
    'island_felt_blue_waves',
    'island_felt_clover',
    'island_felt_cobblestone',
    'island_felt_meadow',
    'island_felt_wood_planks',
    'island_felt_yellow_checker',
    'island_felt_yellow_sand',
  };

  // Explicit migration for the retired island set. Only these exact IDs
  // are remapped; unknown or corrupt IDs still fail normal validation.
  static const retiredIslandItems = <String, String>{
    'island_tree_house': 'island_felt_round_house',
    'palm_hammock': 'island_felt_blue_hammock',
    'bench': 'island_felt_yellow_bench',
    'island_tea_table': 'island_felt_flower_table',
    'treasure_chest': 'island_felt_toy_basket',
    'morning_glories': 'island_felt_tulip_pair',
    'island_mushrooms': 'island_felt_red_mushrooms',
    'wise_tree': 'island_felt_storybook_tree',
    'palm_tree': 'woodland_deciduous_tree',
    'flower_rocks': 'woodland_flower_rock',
    'mini_volcano': 'island_felt_rounded_rocks',
    'rainbow_volcano': 'woodland_mossy_boulders',
    'hot_spring': 'woodland_petal_rock',
    'stepping_stones': 'island_felt_grassy_stump',
    'island_sign': 'island_felt_wood_sign',
    'mailbox': 'island_felt_gift_box',
    'pirate_boat': 'island_felt_pinwheel',
    'starfish': 'island_felt_yellow_butterfly',
    'rainbow_sun': 'island_felt_rainbow_cloud',
    'flower_rug': 'island_felt_cloud_rug',
    'rainbow_rug': 'leaf_rug',
    'accordion': 'island_felt_xylophone',
    'guitar': 'island_felt_toy_drum',
    'tambourine': 'island_felt_toy_tambourine',
    'bucket': 'island_felt_block_tower',
    'watering_can': 'island_felt_toy_telescope',
    'tile_leaves': 'island_felt_clover',
    'tile_morning_glory': 'island_felt_meadow',
    'tile_ocean': 'island_felt_blue_waves',
    'tile_patchwork': 'island_felt_yellow_checker',
    'tile_rainbow': 'island_felt_yellow_sand',
    'tile_stars': 'island_felt_autumn_leaves',
    'tile_stripe': 'island_felt_cobblestone',
    'tile_wood': 'island_felt_wood_planks',
  };

  static String migrateRetiredIslandItem(String item) =>
      retiredIslandItems[item] ?? item;

  static String assetPath(String item) {
    final extension = isNativeFloorTile(item) || isNightWallpaper(item) ||
            moonlitFurniture.containsKey(item)
        ? 'webp' : 'png';
    return 'assets/room/${assetFolder(item)}/$item.$extension';
  }

  static String assetFolder(String item) {
    if (moonlitFurniture.containsKey(item)) return 'furniture/moonlit_grove';
    if (_madoromiSizes.containsKey(item)) return 'furniture/madoromi_forest';
    if (_islandFurniture.contains(item)) return 'furniture/island';
    if (_islandNature.contains(item)) return 'nature/island';
    if (_islandItems.contains(item)) return 'items/island';
    if (_islandPatterns.contains(item)) return 'patterns/island';
    if (isNativeFloorTile(item)) return 'floors';
    if (isNightWallpaper(item)) return 'wallpapers';
    for (final slot in shared) {
      if (slot.roseItems.containsKey(item)) return 'furniture/rose_cottage';
    }
    for (final slot in values) {
      if (slot.items.containsKey(item)) {
        return slot.style == RoomStyle.sunlit
            ? 'furniture/sunlit'
            : 'furniture/night_forest';
      }
    }
    throw ArgumentError.value(item, 'item', 'Unknown room asset');
  }

  // Normalized footprint of the drawn furniture in the tall scene.
  // Keeping the original x/y fractions preserves version 2 saved positions.
  ({double width, double height}) placementSizeFor(String? item) {
    final original = sizeFor(item);
    if (fixed) return original;
    return (
      width: original.width * RoomLayout.furnitureScale,
      height: original.height * RoomLayout.furnitureScale *
          RoomLayout.sceneAspectRatio,
    );
  }

  // The original item's dimensions, not the category currently displaying it.
  ({double width, double height}) sizeFor(String? item) {
    if (item != null) {
      final grove = moonlitFurniture[item];
      if (grove != null) {
        return (
          width: grove.width / RoomLayout.furnitureScale,
          height: grove.height / RoomLayout.furnitureScale,
        );
      }
      final madoromiSize = _madoromiSizes[item];
      if (madoromiSize != null) return madoromiSize;
      final woodlandSize = _woodlandSizes[item];
      if (woodlandSize != null) return woodlandSize;
      final islandSize = _islandSizes[item];
      if (islandSize != null) return islandSize;
      for (final slot in values) {
        if (slot.items.containsKey(item)) {
          return (width: slot.width, height: slot.height);
        }
      }
      final remote = RemoteFurnitureCatalog.current?.item(item);
      if (remote != null) {
        return (width: remote.slot.width, height: remote.slot.height);
      }
      if (roseItems.containsKey(item)) {
        if (item == 'rose_sofa' || item == 'rose_armchair') {
          return (width: sofa.width, height: sofa.height);
        }
        return (width: width, height: height);
      }
    }
    return (width: category.width, height: category.height);
  }
}

/// The ten player-facing tabs. Keep the original slots underneath so saved
/// layouts, presets, prices and remote furniture IDs remain compatible.
enum RoomCategory {
  house('おうち', [RoomSlot.house]),
  floor('床', [RoomSlot.floor]),
  wall('壁紙', [RoomSlot.wall]),
  bed('寝床', [RoomSlot.bed]),
  seat('家具', [RoomSlot.seat, RoomSlot.table, RoomSlot.storage]),
  light('照明', [RoomSlot.light]),
  plants('植物・岩', [
    RoomSlot.plants, RoomSlot.trees, RoomSlot.shrubs, RoomSlot.rocks,
  ]),
  ornament('飾り', [
    RoomSlot.ornament, RoomSlot.plush, RoomSlot.branch,
    RoomSlot.window, RoomSlot.wallArt,
  ]),
  fabric('布もの', [RoomSlot.fabric, RoomSlot.pillow, RoomSlot.rug]),
  food('暮らし', [RoomSlot.food, RoomSlot.hobby]);

  const RoomCategory(this.label, this.slots);
  final String label;
  final List<RoomSlot> slots;

  static RoomCategory of(RoomSlot slot) =>
      values.singleWhere((group) => group.slots.contains(slot.category));

  /// A shared item (e.g. a plush toy) appears once, preferring the slot
  /// currently being edited. All other items keep their original slot.
  Map<String, RoomSlot> itemSlots(RoomSlot selected) {
    if (!slots.contains(selected)) {
      throw ArgumentError.value(selected, 'selected');
    }
    return {
      for (final slot in slots.reversed)
        for (final item in slot.choices.keys) item: slot,
      for (final item in selected.choices.keys) item: selected,
    };
  }
}

typedef RoomPiece = ({String? item, double x, double y, bool flipped});

class RoomLayout {
  static const double sceneAspectRatio = 2 / 3;
  static const double furnitureScale = .8;
  static const double wallFraction = .30;
  // The floor is a grid of square tiles, four across. Stamped tiles override
  // single cells; the rendered rows follow the floor height (five in the
  // 2:3 scene), with room to spare in saved data.
  static const int floorColumns = 4;
  static const int floorMaxRows = 8;

  const RoomLayout.initial()
      : style = RoomStyle.forest,
        _changes = const {},
        floorCells = const {};

  // The room a new player starts with: a small, warm Japanese room with
  // almost no furniture. The forest pieces are explicitly empty, since the
  // shared defaults would otherwise furnish the room with the wild set.
  const RoomLayout.starting()
      : style = RoomStyle.sunlit,
        _changes = const {
          RoomSlot.floor: [
            (item: 'tatami_02', x: .5, y: .75, flipped: false),
          ],
          RoomSlot.wall: [
            (item: 'panel_wall', x: .5, y: .24, flipped: false),
          ],
          RoomSlot.house: [
            (item: null, x: .45, y: .39, flipped: false),
          ],
          RoomSlot.bed: [
            (item: null, x: .31, y: .72, flipped: false),
          ],
          RoomSlot.light: [
            (item: 'cream_lamp', x: .1, y: .376, flipped: false),
          ],
          RoomSlot.seat: [
            (item: null, x: .71, y: .79, flipped: false),
          ],
          RoomSlot.plants: [
            (item: null, x: .13, y: .56, flipped: false),
          ],
          RoomSlot.ornament: [
            (item: null, x: .46, y: .88, flipped: false),
          ],
          RoomSlot.branch: [
            (item: null, x: .22, y: .115, flipped: false),
          ],
          RoomSlot.rocks: [
            (item: null, x: .85, y: .92, flipped: false),
          ],
          RoomSlot.table: [
            (item: 'tea_table', x: .405, y: .69, flipped: false),
          ],
          RoomSlot.pillow: [
            (item: 'flower_pillow', x: .285, y: .87, flipped: false),
          ],
        },
        floorCells = const {};
  RoomLayout._(this.style, Map<RoomSlot, List<RoomPiece>> changes,
      [this.floorCells = const {}])
      : _changes = Map.unmodifiable(changes) {
    // Every change is keyed by its category slot, never by an alias such as
    // `lamp` (its category is `light`). An alias key would be invisible to
    // [pieces] and would break the next save/load round-trip.
    assert(
      _changes.keys.every((slot) => slot.category == slot),
      'RoomLayout changes must be keyed by category slots',
    );
  }

  final RoomStyle style;
  final Map<RoomSlot, List<RoomPiece>> _changes;
  // Cell index (row * floorColumns + col) to stamped tile. Empty means the
  // whole floor shows its base pattern.
  final Map<int, String> floorCells;
  bool get isInitial =>
      style == RoomStyle.forest && _changes.isEmpty && floorCells.isEmpty;

  RoomLayout switchStyle(RoomStyle next) =>
      style == next ? this : RoomLayout._(next, _changes, floorCells);

  // Changing the background never changes the furnishings. A preset is an
  // explicit reset of the entire shared scene.
  RoomLayout resetCurrent() => RoomLayout.preset(style);

  // Drop preset pieces the player no longer owns, keeping their positions.
  // A sold piece must not block the whole reset: the room still gets
  // everything owned back, and the missing slots simply stay empty.
  RoomLayout withoutUnownedItems(bool Function(String item) owns) {
    var layout = this;
    for (final slot in RoomSlot.shared) {
      layout = layout._replace(slot, [
        for (final piece in pieces(slot))
          (
            item: piece.item != null && owns(piece.item!)
                ? piece.item
                : null,
            x: piece.x,
            y: piece.y,
            flipped: piece.flipped,
          ),
      ]);
    }
    return layout;
  }

  // Clear every shared category, including all copies and both surfaces.
  // Keep the background and an empty entry so each category can be used again.
  RoomLayout clearAll() {
    var layout = this;
    for (final slot in RoomSlot.shared) {
      layout = layout._replace(slot, [(
        item: null,
        x: slot.x,
        y: slot.y,
        flipped: false,
      )]);
    }
    return layout._withFloorCells(const {});
  }

  factory RoomLayout.preset(RoomStyle style) {
    var layout = const RoomLayout.initial().switchStyle(style);
    for (final slot in RoomSlot.shared) {
      final sources = style.slots.where((s) => s.category == slot);
      final source = sources.isEmpty ? slot : sources.single;
      layout = layout._replace(slot, [(
        item: sources.isEmpty ? null : source.items.keys.first,
        x: slot.fixed ? slot.x : source.x,
        y: slot.fixed ? slot.y : source.y,
        flipped: false,
      )]);
    }
    return layout;
  }

  // A single empty entry remembers the last position when a category is empty.
  // Index zero also represents the original single-item save format.
  List<RoomPiece> pieces(RoomSlot slot) {
    slot = slot.category;
    return _changes[slot] ?? List.unmodifiable([(
      item: slot.preset && slot.style == RoomStyle.forest
          ? slot.items.keys.first
          : null,
      x: slot.x,
      y: slot.y,
      flipped: false,
    )]);
  }

  RoomPiece operator [](RoomSlot slot) => pieces(slot).first;

  RoomLayout choose(RoomSlot slot, String? item, {int index = 0}) {
    slot = slot.category;
    if (item != null && !slot.choices.containsKey(item)) {
      throw ArgumentError.value(item, slot.name);
    }
    final placed = pieces(slot);
    final current = placed[index];
    if (current.item == item) return this;
    final updated = placed.toList();
    final spot = style == RoomStyle.moonlit ? moonlitFurniture[item] : null;
    if (spot != null && !placed.any((p) => p.item == item)) {
      updated[index] = _position(slot, item, spot.x, spot.y);
    } else if (item == null && updated.length > 1) {
      updated.removeAt(index);
    } else {
      updated[index] = slot.fixed
          ? (item: item, x: slot.x, y: slot.y, flipped: false)
          : _position(
              slot,
              item,
              current.x,
              current.y,
              flipped: current.flipped,
            );
    }
    return _replace(slot, updated);
  }

  static RoomPiece _position(
    RoomSlot slot,
    String? item,
    double x,
    double y, {
    bool flipped = false,
  }) {
    final size = slot.placementSizeFor(item);
    return (
      item: item,
      x: x.clamp(size.width / 2, 1 - size.width / 2),
      y: y.clamp(size.height / 2, 1 - size.height / 2),
      flipped: flipped,
    );
  }

  RoomLayout move(RoomSlot slot, double x, double y, {int index = 0}) {
    slot = slot.category;
    if (slot.fixed) return this;
    final current = pieces(slot);
    final moved = _position(
      slot,
      current[index].item,
      x,
      y,
      flipped: current[index].flipped,
    );
    if (current[index] == moved) return this;
    return _replace(slot, current.toList()..[index] = moved);
  }

  RoomLayout duplicate(RoomSlot slot, {int index = 0}) {
    slot = slot.category;
    if (slot.fixed) return this;
    final current = pieces(slot);
    final source = current[index];
    if (source.item == null) return choose(slot, slot.choices.keys.first, index: index);
    // Prefer an adjacent spot. For large furniture, try the other side or
    // above/below before falling back to a partially overlapping position.
    final size = slot.placementSizeFor(source.item);
    final dx = size.width;
    final dy = size.height;
    var next = source;
    var best = -1.0;
    for (final (x, y) in [
      (dx, 0.0),
      (-dx, 0.0),
      (0.0, -dy),
      (0.0, dy),
      (dx, -dy),
      (-dx, -dy),
      (dx, dy),
      (-dx, dy),
    ]) {
      final candidate = _position(
        slot,
        source.item,
        source.x + x,
        source.y + y,
        flipped: source.flipped,
      );
      var space = 1.0;
      for (final other in current) {
        final gapX = (other.x - candidate.x) / dx;
        final gapY = (other.y - candidate.y) / dy;
        final distance = gapX * gapX + gapY * gapY;
        if (distance < space) space = distance;
      }
      if (space > best) {
        next = candidate;
        best = space;
      }
      if (best == 1) break;
    }
    return _replace(slot, [...current, next]);
  }

  // Mirror the selected copy left-right. Surfaces cannot be flipped,
  // and an empty entry has nothing to mirror.
  RoomLayout flip(RoomSlot slot, {int index = 0}) {
    slot = slot.category;
    if (slot.fixed) return this;
    final current = pieces(slot);
    final source = current[index];
    if (source.item == null) return this;
    final updated = current.toList()
      ..[index] = (
        item: source.item,
        x: source.x,
        y: source.y,
        flipped: !source.flipped,
      );
    return _replace(slot, updated);
  }

  // Paste one tile onto a single floor cell, or lift it with a null item.
  // Stamping the base pattern stores nothing: the cell already shows it.
  RoomLayout stampFloor(int row, int col, String? item) {
    if (row < 0 || row >= floorMaxRows || col < 0 || col >= floorColumns) {
      throw ArgumentError.value(
        '($row, $col)',
        'cell',
        'Outside the floor grid',
      );
    }
    if (item != null && !RoomSlot.isTiledFloor(item)) {
      throw ArgumentError.value(
        item,
        'item',
        'Only tiled floors can be stamped',
      );
    }
    final index = row * floorColumns + col;
    if (item == null || item == this[RoomSlot.floor].item) {
      if (!floorCells.containsKey(index)) return this;
      final cells = Map<int, String>.of(floorCells)..remove(index);
      return _withFloorCells(cells);
    }
    if (floorCells[index] == item) return this;
    return _withFloorCells({...floorCells, index: item});
  }

  RoomLayout clearFloorCells() =>
      floorCells.isEmpty ? this : _withFloorCells(const {});

  RoomLayout _withFloorCells(Map<int, String> cells) =>
      RoomLayout._(style, _changes, Map<int, String>.unmodifiable(cells));

  RoomLayout _replace(RoomSlot slot, List<RoomPiece> pieces) {
    slot = slot.category;
    final changes = {..._changes, slot: List<RoomPiece>.unmodifiable(pieces)};
    if (pieces.length == 1 &&
        pieces.first == const RoomLayout.initial()[slot]) {
      changes.remove(slot);
    }
    return RoomLayout._(style, changes, floorCells);
  }

  static Map<String, Object?> _encode(RoomPiece piece) => {
    'item': piece.item,
    'x': piece.x,
    'y': piece.y,
    if (piece.flipped) 'flipped': true,
  };

  Map<String, Object> toJson() {
    final entries = <String, Object>{};
    for (final entry in _changes.entries) {
      entries[entry.key.name] = {
        ..._encode(entry.value.first),
        if (entry.value.length > 1)
          'extra': entry.value.skip(1).map(_encode).toList(),
      };
    }
    if (floorCells.isNotEmpty) {
      final base = entries['floor'] as Map<String, Object?>? ??
          _encode(pieces(RoomSlot.floor).first);
      entries['floor'] = {
        ...base,
        'cells': {
          for (final cell in floorCells.entries)
            cell.key.toString(): cell.value,
        },
      };
    }
    return {
      'version': 2,
      if (style != RoomStyle.forest) 'style': style.name,
      ...entries,
    };
  }

  /// Every furniture id placed in the room, including stamped floor tiles.
  Iterable<String> get allItemIds sync* {
    for (final slot in RoomSlot.shared) {
      for (final piece in pieces(slot)) {
        if (piece.item != null) yield piece.item!;
      }
    }
    yield* floorCells.values;
  }

  /// Check saved furniture against the bundled set and the published remote
  /// catalog, once the hosted content has loaded. Remote ids must stay
  /// listed in the release, exactly like remote residents; a floor cell
  /// must hold a tile, bundled or remote. Runs after decoding, because the
  /// save is read before the catalog arrives.
  static void validateSavedFurniture(
    RoomLayout room,
    Iterable<String> inventoryIds,
  ) {
    final catalog = RemoteFurnitureCatalog.current;
    for (final id in {...room.allItemIds, ...inventoryIds}) {
      if (!RoomSlot.isBundledItem(id) && !(catalog?.isRemote(id) ?? false)) {
        throw FormatException('Saved furniture absent from catalog: $id');
      }
    }
    for (final cell in room.floorCells.values) {
      if (!RoomSlot.isTiledFloor(cell)) {
        throw FormatException('Saved floor cell is not a tile: $cell');
      }
    }
  }

  factory RoomLayout.fromJson(Object? data) {
    if (data is! Map) throw const FormatException('Invalid room layout');
    final version = data['version'];
    if (version != null && version != 2) {
      throw FormatException('Unknown room layout version: $version');
    }
    final style = switch (data['style']) {
      null || 'forest' => RoomStyle.forest,
      'sunlit' => RoomStyle.sunlit,
      'madoromi' => RoomStyle.madoromi,
      'moonlit' => RoomStyle.moonlit,
      _ => throw FormatException('Unknown room background: ${data['style']}'),
    };
    // The released starting-room constructor wrote a hidden lamp alias
    // alongside the canonical light slot (before ac8c98c). Repair only
    // that exact emitted alias; other version 2 aliases remain invalid.
    if (version == 2 && data.containsKey('lamp')) {
      final lamp = data['lamp'];
      if (lamp is Map &&
          lamp.length == 3 &&
          lamp['item'] == 'cream_lamp' &&
          lamp['x'] == .1 &&
          lamp['y'] == .376) {
        final light = data['light'];
        final repaired = Map<Object?, Object?>.of(data)..remove('lamp');
        // The untouched starting slot was empty. If the player changed
        // the visible canonical slot, retain their choice instead.
        if (light is Map &&
            light.length == 3 &&
            light.containsKey('item') &&
            light['item'] == null &&
            light['x'] == .84 &&
            light['y'] == .59) {
          repaired['light'] = lamp;
        }
        data = repaired;
      }
    }
    final legacy = version == null;
    var layout = legacy
        ? RoomLayout.preset(style)
        : const RoomLayout.initial().switchStyle(style);
    for (final slot in RoomSlot.values) {
      if (!data.containsKey(slot.name)) continue;
      if (!legacy && slot.category != slot) {
        throw FormatException('Legacy category in version 2: ${slot.name}');
      }
      final first = data[slot.name];
      if (first is! Map) {
        throw FormatException('Invalid placement: ${slot.name}');
      }
      final extra = first['extra'] ?? const [];
      if (extra is! List || (slot.fixed && extra.isNotEmpty)) {
        throw FormatException('Invalid placement: ${slot.name}');
      }
      final pieces = <RoomPiece>[];
      for (final value in [first, ...extra]) {
        if (value is! Map ||
            !value.containsKey('item') ||
            value['x'] is! num ||
            value['y'] is! num ||
            (value['flipped'] != null && value['flipped'] is! bool)) {
          throw FormatException('Invalid placement: ${slot.name}');
        }
        final rawItem = value['item'];
        final item = rawItem is String
            ? RoomSlot.migrateRetiredIslandItem(rawItem) : rawItem;
        if (item == null && extra.isNotEmpty) {
          throw FormatException('Empty placement: ${slot.name}');
        }
        // A bundled id in the wrong slot is corrupt. An unknown id may be
        // a remote item from a release that has not loaded yet; the save is
        // decoded now and validated against the published catalog once it
        // arrives (see validateSavedFurniture).
        if (item != null &&
            (item is! String ||
                (RoomSlot.isBundledItem(item) &&
                    !slot.choices.containsKey(item)))) {
          throw FormatException('Invalid item: ${slot.name}: $item');
        }
        final target = slot.category;
        pieces.add(
          slot.fixed
              ? (
                  item: item as String?,
                  x: target.x,
                  y: target.y,
                  flipped: false,
                )
              : _position(
                  target,
                  item as String?,
                  (value['x'] as num).toDouble(),
                  (value['y'] as num).toDouble(),
                  flipped: value['flipped'] == true,
                ),
        );
      }
      if (!legacy || slot.style == style) {
        layout = layout._replace(slot.category, pieces);
      }
    }
    // The last active legacy room becomes the shared room. Explicitly placed
    // furniture in the inactive room is retained too, without importing its
    // untouched defaults or overriding the active wallpaper and floor.
    if (legacy) {
      for (final slot in RoomSlot.values) {
        if (slot.style == style || slot.fixed || !data.containsKey(slot.name)) {
          continue;
        }
        final first = data[slot.name] as Map;
        final extra = first['extra'] as List? ?? const [];
        final target = slot.category;
        final imported = [
          for (final value in [first, ...extra])
            if (value['item'] != null)
              _position(target, RoomSlot.migrateRetiredIslandItem(value['item'] as String),
                  (value['x'] as num).toDouble(), (value['y'] as num).toDouble()),
        ];
        if (imported.isNotEmpty) {
          layout = layout._replace(target, [
            ...layout.pieces(target).where((p) => p.item != null),
            ...imported,
          ]);
        }
      }
    }
    final floorData = data['floor'];
    if (floorData is Map && floorData.containsKey('cells')) {
      final rawCells = floorData['cells'];
      if (rawCells is! Map) {
        throw const FormatException('Invalid floor cells');
      }
      final cells = <int, String>{};
      for (final cell in rawCells.entries) {
        final index = int.tryParse(cell.key.toString());
        final rawItem = cell.value;
        final item = rawItem is String
            ? RoomSlot.migrateRetiredIslandItem(rawItem) : rawItem;
        // A bundled non-tile in a cell is corrupt. An unknown id may be a
        // remote tile from a release that has not loaded yet; it is checked
        // against the published catalog once it arrives.
        if (index == null ||
            index < 0 ||
            index >= floorColumns * floorMaxRows ||
            item is! String ||
            (RoomSlot.isBundledItem(item) && !RoomSlot.isTiledFloor(item))) {
          throw FormatException('Invalid floor cell: ${cell.key}');
        }
        cells[index] = item;
      }
      layout = layout._withFloorCells(cells);
    }
    return layout;
  }
}
