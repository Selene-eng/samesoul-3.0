import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../core/utils/phone_reminder_bridge.dart';
import '../../shared/widgets/samesoul_widgets.dart';

/// 根据 ChatMessage.richWidgetType 分发豆包同款富交互输出卡片
class DoubaoRichMessageAttachment extends StatelessWidget {
  const DoubaoRichMessageAttachment({super.key, required this.type});
  final String type;

  @override
  Widget build(BuildContext context) {
    if (type == 'doubao_route_map' || type.startsWith('doubao_route_map:')) {
      final regionKey = type.contains(':') ? type.split(':').last : 'zhengzhou';
      return DoubaoRouteMapCard(initialRegionKey: regionKey);
    }
    if (type.startsWith('phone_alarm_card:')) {
      final parsed = PhoneReminderItem.tryParseDescriptor(type);
      if (parsed != null) {
        return PhoneAlarmBookingCard(item: parsed);
      }
    }
    return switch (type) {
      'cloud_pc_table' => const CloudPcHeadphoneTableCard(),
      'cloud_pc_gold_doc' => const CloudPcGoldResearchCard(),
      'cloud_pc_snake_game' => const CloudPcSnakeGameCard(),
      'cloud_pc_flight_hotel' => const CloudPcFlightHotelCard(),
      _ => const SizedBox.shrink(),
    };
  }
}

class _RegionRoutePreset {
  const _RegionRoutePreset({
    required this.key,
    required this.cityShort,
    required this.tabs,
    required this.districtWatermarks,
    required this.mapPinsTab1,
    required this.mapPinsTab2,
    required this.mapPinsOverview,
    required this.tab1Pois,
    required this.tab2Pois,
    required this.overviewPois,
    required this.scenicDealCards,
  });

  final String key;
  final String cityShort;
  final List<String> tabs;
  final (String, String) districtWatermarks;
  final (String startEmoji, String startLabel, String endEmoji, String endLabel) mapPinsTab1;
  final (String midEmoji, String midLabel, String endEmoji, String endLabel) mapPinsTab2;
  final (String centerLabel, String p1Label, String p2Label) mapPinsOverview;
  final List<(String, String, List<Color>, String, String)> tab1Pois;
  final List<(String, String, List<Color>, String, String)> tab2Pois;
  final List<(String, String, List<Color>, String, String)> overviewPois;
  final List<_ScenicSpotDealItem> scenicDealCards;
}

class _ScenicSpotDealItem {
  const _ScenicSpotDealItem({
    required this.name,
    required this.rankBadge,
    required this.audienceTag,
    required this.reviewCountText,
    required this.artTheme,
    required this.hoursAndTips,
    required this.deals,
  });

  final String name;
  final String rankBadge;
  final String audienceTag;
  final String reviewCountText;
  final String artTheme; // 'meadow_horses' | 'green_arch' | 'water_town' | 'forest_lake' | 'great_wall' | 'bamboo_mountain'
  final String hoursAndTips;
  final List<(String price, String discount, String title)> deals;
}

const Map<String, _RegionRoutePreset> _kRegionPresets = {
  'zhengzhou': _RegionRoutePreset(
    key: 'zhengzhou',
    cityShort: '郑州周边',
    tabs: ['总览', '方案一：新密伏羲山一日游', '方案二：绿博园+黄河风景名胜区'],
    districtWatermarks: ('荥阳市', '新密市'),
    mapPinsTab1: ('🏙️', '郑州市区', '🏞️', '伏羲山凤泉湖·小马高...'),
    mapPinsTab2: ('🌿', '郑州绿博园', '🌊', '黄河风景名胜区'),
    mapPinsOverview: ('郑州市区出发', '方案一：伏羲山', '方案二：绿博园+黄河'),
    tab1Pois: [
      ('郑州市区', '中原区 | 地市级地名', [Color(0xFF38BDF8), Color(0xFF0284C7)], '🏙️', '出发地：建议周六早 07:45 出发走郑少高速，全程约 52 公里（55 分钟）。'),
      ('伏羲山凤泉湖·小马高原', '2.6万条评价 · 高山草甸', [Color(0xFF4ADE80), Color(0xFF16A34A)], '🐎', '海拔约 900 米云上草甸，适合散步拍照与山顶轻徒步，17:30 停止入园。'),
    ],
    tab2Pois: [
      ('郑州绿博园', '中牟县 | 4A 生态园林', [Color(0xFF34D399), Color(0xFF059669)], '🌿', '上午游览约 3 小时，园区面积大，推荐租双人自行车环湖骑行。'),
      ('郑州黄河风景名胜区', '惠济区 | 08:00–18:00', [Color(0xFFFBBF24), Color(0xFFD97706)], '🌊', '下午打卡炎黄二帝塑像与邙山观景台，俯瞰黄河开阔河道。'),
    ],
    overviewPois: [
      ('方案一：新密伏羲山线', '西南方向 · 单程 52km', [Color(0xFF38BDF8), Color(0xFF2563EB)], '⛰️', '适合喜欢高山草甸与自然风光的轻松自驾一日游。'),
      ('方案二：绿博园+黄河线', '东线转北线 · 环线 68km', [Color(0xFFFBBF24), Color(0xFFD97706)], '🏛️', '兼顾生态园林骑行与黄河人文景观，路况平缓适合带长辈同行。'),
    ],
    scenicDealCards: [
      _ScenicSpotDealItem(
        name: '伏羲山凤泉湖·小马高原景区',
        rankBadge: '新密市自然景观好评榜第4名',
        audienceTag: '情侣',
        reviewCountText: '2.6万条评价',
        artTheme: 'meadow_horses',
        hoursAndTips: '营业时间 08:00–18:00（17:30 停止入园）· 停车场充裕，山顶温差约 4℃ 建议带薄外套',
        deals: [
          ('¥66', '6.6折', '【随买随用|成人小套票】凤泉湖+小马高原联票'),
          ('¥38', '9.5折', '【随买随用】小马高原成人大门票'),
        ],
      ),
      _ScenicSpotDealItem(
        name: '郑州绿博园',
        rankBadge: '中牟县景点人气榜第4名',
        audienceTag: '情侣',
        reviewCountText: '3万条评价',
        artTheme: 'green_arch',
        hoursAndTips: '营业时间 08:30–19:00 · 园区占地近 3000 亩，北门入园租观光车最省体力',
        deals: [
          ('¥312', '8.6折', '【郑州绿博园4位成人+环园电瓶车畅行套票】'),
          ('¥162', '8.8折', '【郑州绿博园5位成人家庭欢享团购票】'),
        ],
      ),
    ],
  ),
  'shanghai': _RegionRoutePreset(
    key: 'shanghai',
    cityShort: '上海周边',
    tabs: ['总览', '方案一：朱家角古镇+淀山湖', '方案二：崇明东平森林公园'],
    districtWatermarks: ('青浦区', '崇明岛'),
    mapPinsTab1: ('🏙️', '上海市区', '🛶', '朱家角古镇·淀山湖...'),
    mapPinsTab2: ('🌲', '东平国家森林公园', '🦩', '西沙明珠湖湿地'),
    mapPinsOverview: ('人民广场出发', '方案一：青浦水乡线', '方案二：崇明生态线'),
    tab1Pois: [
      ('上海市区', '静安/黄浦 | 地铁17号线直达', [Color(0xFF38BDF8), Color(0xFF0284C7)], '🏙️', '自驾走沪渝高速约 50 分钟，或乘地铁 17 号线直达朱家角站。'),
      ('朱家角古镇·课植园', '5.8万条评价 · 江南水乡', [Color(0xFF34D399), Color(0xFF059669)], '🛶', '上午放生桥喝阿婆茶、坐手摇船，下午淀山湖彩虹步道看日落。'),
    ],
    tab2Pois: [
      ('东平国家森林公园', '崇明区 | 华东最大平原森林', [Color(0xFF4ADE80), Color(0xFF16A34A)], '🌲', '水杉林负氧离子充沛，可喂梅花鹿、租双人单车慢骑。'),
      ('西沙明珠湖景区', '崇明西端 | 候鸟湿地日落', [Color(0xFFFBBF24), Color(0xFFD97706)], '🦩', '栈道观江景与湿地水杉，傍晚吃崇明农家菜返程。'),
    ],
    overviewPois: [
      ('方案一：青浦水乡环湖', '西线 · 单程 48km', [Color(0xFF38BDF8), Color(0xFF2563EB)], '🛶', '江南古镇手摇船 + 淀山湖日落咖啡，轻松不累。'),
      ('方案二：崇明森林吸氧', '北线过长江隧桥 · 66km', [Color(0xFF34D399), Color(0xFF059669)], '🌲', '适合周末逃离市区吸氧骑行与家庭聚餐。'),
    ],
    scenicDealCards: [
      _ScenicSpotDealItem(
        name: '朱家角古镇课植园景区',
        rankBadge: '青浦区古镇人气榜第1名',
        audienceTag: '周末漫步',
        reviewCountText: '5.8万条评价',
        artTheme: 'water_town',
        hoursAndTips: '古镇全天开放（课植园 08:30–16:30）· 建议避开正午高峰，傍晚亮灯更有韵味',
        deals: [
          ('¥68', '7.5折', '【随买随用|古镇四景点联票+手摇船体验】'),
          ('¥36', '9.0折', '【随买随用】课植园+和心园成人联票'),
        ],
      ),
      _ScenicSpotDealItem(
        name: '东平国家森林公园',
        rankBadge: '崇明区自然景观好评榜第2名',
        audienceTag: '情侣骑行',
        reviewCountText: '3.4万条评价',
        artTheme: 'forest_lake',
        hoursAndTips: '营业时间 08:30–16:30 · 1号门入园即可租借双人脚踏车与电瓶车',
        deals: [
          ('¥59', '8.4折', '【随买随用|成人大门票】水杉秘境森林步道'),
          ('¥138', '7.8折', '【双人森林门票+2小时双人骑行套票】'),
        ],
      ),
    ],
  ),
  'hangzhou': _RegionRoutePreset(
    key: 'hangzhou',
    cityShort: '杭州莫干山',
    tabs: ['总览', '方案一：西溪湿地+龙井村', '方案二：德清莫干山竹海'],
    districtWatermarks: ('余杭区', '德清县'),
    mapPinsTab1: ('🏙️', '杭州市区', '🍵', '西溪湿地·龙井问茶...'),
    mapPinsTab2: ('🎋', '莫干山风景名胜区', '☕', '庾村文化市集'),
    mapPinsOverview: ('武林广场出发', '方案一：西溪龙井', '方案二：莫干山竹海'),
    tab1Pois: [
      ('西溪国家湿地公园', '8.2万条评价 · 摇橹船寻幽', [Color(0xFF34D399), Color(0xFF059669)], '🛶', '周家村入园坐摇橹船穿行芦苇荡，清幽避晒。'),
      ('龙井村·九溪烟树', '西湖龙井核心产区', [Color(0xFF4ADE80), Color(0xFF16A34A)], '🍵', '午后沿九溪十八涧涉水徒步，在茶农院落喝明前龙井。'),
    ],
    tab2Pois: [
      ('莫干山风景名胜区', '德清县 | 剑池飞瀑与竹海', [Color(0xFF38BDF8), Color(0xFF0284C7)], '🎋', '杭州自驾约 1 小时直达，山间民国别墅群与竹林步道凉爽宜人。'),
      ('庾村文化市集', '山脚复古钟楼广场', [Color(0xFFFBBF24), Color(0xFFD97706)], '☕', '喂白鸽、逛手作面包坊与竹林景观咖啡馆。'),
    ],
    overviewPois: [
      ('方案一：西溪摇橹+龙井', '城西茶山线 · 18km', [Color(0xFF34D399), Color(0xFF059669)], '🍵', '不用出远门即可享受湿地摇橹船与茶山徒步。'),
      ('方案二：莫干山竹海度假', '北向高速 · 58km', [Color(0xFF38BDF8), Color(0xFF2563EB)], '🎋', '竹海飞瀑+民国风情小镇，适合情侣周末微度假。'),
    ],
    scenicDealCards: [
      _ScenicSpotDealItem(
        name: '西溪国家湿地公园',
        rankBadge: '西湖区自然景观好评榜第2名',
        audienceTag: '情侣',
        reviewCountText: '8.2万条评价',
        artTheme: 'water_town',
        hoursAndTips: '营业时间 07:30–18:30 · 周家村主码头摇橹船建议早 9 点前取号',
        deals: [
          ('¥115', '8.2折', '【随买随用|成人大门票+环园电瓶船联票】'),
          ('¥70', '8.8折', '【随买随用】西溪湿地收费区成人门票'),
        ],
      ),
      _ScenicSpotDealItem(
        name: '莫干山风景名胜区',
        rankBadge: '德清县避暑度假榜第1名',
        audienceTag: '竹海徒步',
        reviewCountText: '4.1万条评价',
        artTheme: 'bamboo_mountain',
        hoursAndTips: '营业时间 08:00–17:00 · 自驾统一停庾村集散中心换乘景区接驳车上山',
        deals: [
          ('¥128', '8.5折', '【成人大门票+集散中心往返景交车套票】'),
          ('¥85', '9.0折', '【随买随用】莫干山核心景区成人票'),
        ],
      ),
    ],
  ),
  'beijing': _RegionRoutePreset(
    key: 'beijing',
    cityShort: '北京怀柔',
    tabs: ['总览', '方案一：慕田峪长城+雁栖湖', '方案二：密云古北水镇'],
    districtWatermarks: ('怀柔区', '密云区'),
    mapPinsTab1: ('🏙️', '北京市区', '🧱', '慕田峪长城·雁栖湖...'),
    mapPinsTab2: ('🏮', '古北水镇度假区', '⛰️', '司马台长城夜游'),
    mapPinsOverview: ('三元桥出发', '方案一：怀柔长城雁栖湖', '方案二：古北水镇'),
    tab1Pois: [
      ('慕田峪长城景区', '9.6万条评价 · 植被覆盖率90%', [Color(0xFFFBBF24), Color(0xFFD97706)], '🧱', '人少景美，可乘缆车直达 14 号敌楼，滑道下山趣味十足。'),
      ('雁栖湖西山栈道', '怀柔区 | 免费湖景俯瞰点', [Color(0xFF38BDF8), Color(0xFF0284C7)], '🌊', '下午环湖骑行或走 P5 入口西山步道俯瞰日出东方酒店全景。'),
    ],
    tab2Pois: [
      ('古北水镇度假区', '密云区 | 长城脚下星空小镇', [Color(0xFF34D399), Color(0xFF059669)], '🏮', '逛永顺染坊、山顶教堂看落日、晚间看无人机孔明灯秀。'),
      ('司马台长城', '提灯夜游长城体验', [Color(0xFFF59E0B), Color(0xFFB45309)], '⛰️', '傍晚乘索道登长城俯瞰水镇万家灯火。'),
    ],
    overviewPois: [
      ('方案一：慕田峪+雁栖湖', '京承高速 · 单程 68km', [Color(0xFF38BDF8), Color(0xFF2563EB)], '🧱', '经典长城滑道 + 雁栖湖山水栈道，当日往返轻松。'),
      ('方案二：古北水镇夜游', '京承高速 · 单程 120km', [Color(0xFFFBBF24), Color(0xFFD97706)], '🏮', '适合午后出发，连看落日、提灯游长城与夜景表演。'),
    ],
    scenicDealCards: [
      _ScenicSpotDealItem(
        name: '慕田峪长城景区',
        rankBadge: '怀柔区必玩景点榜第1名',
        audienceTag: '登高赏景',
        reviewCountText: '9.6万条评价',
        artTheme: 'great_wall',
        hoursAndTips: '营业时间 07:30–18:00 · 刷身份证直接检票，14号楼至20号楼视野最佳',
        deals: [
          ('¥175', '8.7折', '【成人门票+往返摆渡车+双程封闭缆车】'),
          ('¥40', '9.5折', '【随买随用】慕田峪成人门票+景区摆渡车'),
        ],
      ),
      _ScenicSpotDealItem(
        name: '古北水镇度假区',
        rankBadge: '密云区度假景区人气榜第1名',
        audienceTag: '情侣夜游',
        reviewCountText: '6.5万条评价',
        artTheme: 'water_town',
        hoursAndTips: '营业时间 09:00–22:30 · 无人机孔明灯秀每晚约 19:40 于日月岛广场上演',
        deals: [
          ('¥120', '8.6折', '【随买随用|古北水镇成人日夜通玩大门票】'),
          ('¥238', '8.0折', '【双人水镇门票+鸳鸯湖摇橹船体验套票】'),
        ],
      ),
    ],
  ),
  'chengdu': _RegionRoutePreset(
    key: 'chengdu',
    cityShort: '成都青城山',
    tabs: ['总览', '方案一：都江堰+青城前山', '方案二：龙泉山丹景台+东安湖'],
    districtWatermarks: ('都江堰市', '龙泉驿区'),
    mapPinsTab1: ('🏙️', '成都市区', '🐼', '都江堰·青城前山...'),
    mapPinsTab2: ('🌄', '龙泉山城市森林公园', '🌊', '东安湖火炬塔'),
    mapPinsOverview: ('犀浦/市区出发', '方案一：青城山都江堰', '方案二：龙泉山看雪山'),
    tab1Pois: [
      ('都江堰景区', '11.2万条评价 · 秦代水利奇迹', [Color(0xFF38BDF8), Color(0xFF0284C7)], '🌊', '推荐从秦堰楼 6 号门由高往下走，省力俯瞰鱼嘴分水与安澜索桥，晚看南桥蓝眼泪。'),
      ('青城山前山风景区', '成都市吸氧徒步榜首', [Color(0xFF34D399), Color(0xFF059669)], '🌲', '古木参天幽静清凉，乘月城湖渡船+步云廊索道直达上清宫。'),
    ],
    tab2Pois: [
      ('龙泉山丹景台（城市之眼）', '龙泉驿 | 360°螺旋观景台', [Color(0xFFFBBF24), Color(0xFFD97706)], '🌄', '天气晴朗可远眺成都天际线与西岭雪山，山顶森林咖啡馆出片。'),
      ('东安湖体育公园', '银沙滩与火炬塔夜景', [Color(0xFF4ADE80), Color(0xFF16A34A)], '🏖️', '环湖绿道骑行，傍晚看湖畔日落与灯光倒影。'),
    ],
    overviewPois: [
      ('方案一：都江堰+青城山', '城际快铁 30min 直达', [Color(0xFF34D399), Color(0xFF059669)], '🌲', '世界双遗产经典线，犀浦高铁半小时即达景区门口。'),
      ('方案二：龙泉山丹景台', '东南方向 · 自驾 55km', [Color(0xFFFBBF24), Color(0xFFD97706)], '🌄', '登高俯瞰三岔湖与城市全景，轻松休闲。'),
    ],
    scenicDealCards: [
      _ScenicSpotDealItem(
        name: '都江堰景区',
        rankBadge: '都江堰市必游景点榜第1名',
        audienceTag: '世界遗产',
        reviewCountText: '11.2万条评价',
        artTheme: 'forest_lake',
        hoursAndTips: '营业时间 08:00–18:00 · 南桥夜景蓝眼泪天黑即亮灯，免费观赏',
        deals: [
          ('¥88', '8.8折', '【随买随用|都江堰成人门票+无线耳麦精讲】'),
          ('¥158', '8.5折', '【一日畅游|都江堰+青城前山成人联票】'),
        ],
      ),
      _ScenicSpotDealItem(
        name: '青城山前山风景区',
        rankBadge: '成都市自然景观好评榜第1名',
        audienceTag: '情侣吸氧',
        reviewCountText: '7.9万条评价',
        artTheme: 'bamboo_mountain',
        hoursAndTips: '营业时间 08:30–17:00 · 索道 16:30 停运，建议下午 2 点前入园',
        deals: [
          ('¥78', '9.2折', '【随买随用】青城前山成人大门票'),
          ('¥135', '8.4折', '【省力套票|门票+往返观光车+步云廊双程索道】'),
        ],
      ),
    ],
  ),
};

/// 1:1 复刻豆包截图：《多方案交互式行程地图 + 下方红框景点榜单与团购门票卡片》（支持全国多地区切换）
class DoubaoRouteMapCard extends StatefulWidget {
  const DoubaoRouteMapCard({super.key, this.initialRegionKey = 'zhengzhou'});
  final String initialRegionKey;

  @override
  State<DoubaoRouteMapCard> createState() => _DoubaoRouteMapCardState();
}

class _DoubaoRouteMapCardState extends State<DoubaoRouteMapCard> {
  late String _regionKey;
  int _selectedTab = 1; // 默认选中截图中的「方案一」

  @override
  void initState() {
    super.initState();
    _regionKey = _kRegionPresets.containsKey(widget.initialRegionKey) ? widget.initialRegionKey : 'zhengzhou';
  }

  @override
  void didUpdateWidget(covariant DoubaoRouteMapCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialRegionKey != widget.initialRegionKey &&
        _kRegionPresets.containsKey(widget.initialRegionKey)) {
      _regionKey = widget.initialRegionKey;
    }
  }

  void _openRouteNavigationSheet(BuildContext context, String stopTitle, String desc) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SamesoulBadge.blue('行程节点详情 · Sentinel 出行核验通过'),
            const SizedBox(height: 8),
            Text(stopTitle, style: SamesoulText.cardTitle),
            const SizedBox(height: 6),
            Text(desc, style: SamesoulText.body),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SamesoulButton(
                    label: '加入周末日程提醒',
                    primary: true,
                    onTap: () {
                      Navigator.pop(ctx);
                      showSamesoulToast(context, '已将「$stopTitle」行程节点加入周末提醒');
                    },
                  ),
                ),
                const SizedBox(width: 8),
                SamesoulButton(label: '关闭', onTap: () => Navigator.pop(ctx)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openScenicSpotDealSheet(BuildContext context, _ScenicSpotDealItem spot) {
    final state = SamesoulScope.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(spot.name, style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(color: const Color(0xFFFFF6E5), borderRadius: BorderRadius.circular(5)),
                  child: Text(spot.rankBadge, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFFB86E00))),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('${spot.reviewCountText} · ${spot.hoursAndTips}', style: SamesoulText.rowSubtitle),
            const SizedBox(height: 12),
            for (final d in spot.deals)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBFB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(color: const Color(0xFFFF4D4F), borderRadius: BorderRadius.circular(4)),
                      child: const Text('团', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                    const SizedBox(width: 7),
                    Text(d.$1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFFF53F3F))),
                    const SizedBox(width: 5),
                    Text(d.$2, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFFF53F3F))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(d.$3, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SamesoulButton(
                    label: '预填门票单进 Sentinel 门禁确认',
                    primary: true,
                    onTap: () {
                      final firstDeal = spot.deals.first;
                      state.approvals.insert(
                        0,
                        ApprovalItem(
                          id: 'ap_ticket_${DateTime.now().millisecondsSinceEpoch}',
                          title: '门票团购预审：${spot.name} ${firstDeal.$1}',
                          source: '来自行程地图团购卡片 · 单笔钱包限额 ¥${state.walletSingleLimit.toInt()} 保护中',
                          gateTag: '钱包支付门禁 · 等你点头',
                          draftPreview: '${firstDeal.$3}（${firstDeal.$1} / ${firstDeal.$2}，支持未核销随时退）',
                        ),
                      );
                      Navigator.pop(ctx);
                      showSamesoulToast(context, '✓ 已放入「今日 → Sentinel 门禁」，点头后才会扣款');
                    },
                  ),
                ),
                const SizedBox(width: 8),
                SamesoulButton(
                  label: '💬 引用追问',
                  onTap: () {
                    Navigator.pop(ctx);
                    state.prepareQuoteChatDraft(
                      emoji: '🏞️',
                      displayTitle: spot.name,
                      fullContext: '${spot.rankBadge}，${spot.hoursAndTips}',
                      draftPrompt: '帮我打个电话问下这个景区本周末人多吗、停车方便吗',
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final preset = _kRegionPresets[_regionKey] ?? _kRegionPresets['zhengzhou']!;
    final tabs = preset.tabs;
    final pois = switch (_selectedTab) {
      1 => preset.tab1Pois,
      2 => preset.tab2Pois,
      _ => preset.overviewPois,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ==================== 1. 多方案交互式行程地图主卡 ====================
        Container(
          margin: const EdgeInsets.only(top: 10),
          height: 292,
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xFFF2F5F8),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Stack(
            children: [
              // 1) 底层手绘路网与蓝色路线曲线
              Positioned.fill(
                child: CustomPaint(
                  painter: _DoubaoRoadMapPainter(
                    mode: _selectedTab,
                    watermarks: preset.districtWatermarks,
                  ),
                ),
              ),

              // 2) 地图中悬浮气泡标签与编号圆点
              if (_selectedTab == 1) ...[
                Positioned(
                  right: 54,
                  top: 52,
                  child: _MapPoiBubble(emoji: preset.mapPinsTab1.$1, label: preset.mapPinsTab1.$2),
                ),
                const Positioned(
                  right: 78,
                  top: 84,
                  child: _MapNumberPin(number: '1'),
                ),
                Positioned(
                  left: 16,
                  top: 120,
                  child: _MapPoiBubble(emoji: preset.mapPinsTab1.$3, label: preset.mapPinsTab1.$4),
                ),
                const Positioned(
                  left: 74,
                  top: 154,
                  child: _MapNumberPin(number: '2'),
                ),
              ] else if (_selectedTab == 2) ...[
                const Positioned(
                  left: 96,
                  top: 112,
                  child: _MapNumberPin(number: '1'),
                ),
                Positioned(
                  right: 22,
                  top: 118,
                  child: _MapPoiBubble(emoji: preset.mapPinsTab2.$1, label: preset.mapPinsTab2.$2),
                ),
                const Positioned(
                  right: 48,
                  top: 148,
                  child: _MapNumberPin(number: '2'),
                ),
                Positioned(
                  left: 52,
                  top: 52,
                  child: _MapPoiBubble(emoji: preset.mapPinsTab2.$3, label: preset.mapPinsTab2.$4),
                ),
                const Positioned(
                  left: 96,
                  top: 82,
                  child: _MapNumberPin(number: '3'),
                ),
              ] else ...[
                Positioned(
                  left: 116,
                  top: 102,
                  child: _MapPoiBubble(emoji: '📍', label: preset.mapPinsOverview.$1),
                ),
                Positioned(
                  left: 22,
                  top: 150,
                  child: _MapPoiBubble(emoji: '⛰️', label: preset.mapPinsOverview.$2),
                ),
                Positioned(
                  right: 18,
                  top: 66,
                  child: _MapPoiBubble(emoji: '🌊', label: preset.mapPinsOverview.$3),
                ),
              ],

              // 3) 顶部「🗺️ 地图」悬浮胶囊 + 方案切换标签栏
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: 0.95),
                        Colors.white.withValues(alpha: 0.78),
                        Colors.white.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => _openRouteNavigationSheet(
                          context,
                          tabs[_selectedTab],
                          '当前展示「${preset.cityShort} · ${tabs[_selectedTab]}」实时驾车路线，周末早高峰建议 08:00 前出发。',
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.map_rounded, size: 15, color: Color(0xFF1AA0F3)),
                              SizedBox(width: 4),
                              Text('地图', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF374151))),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (int i = 0; i < tabs.length; i++)
                                GestureDetector(
                                  onTap: () => setState(() => _selectedTab = i),
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 14),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          tabs[i],
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: _selectedTab == i ? FontWeight.w800 : FontWeight.w500,
                                            color: _selectedTab == i ? const Color(0xFF111111) : const Color(0xFF6B7280),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        AnimatedContainer(
                                          duration: const Duration(milliseconds: 160),
                                          width: _selectedTab == i ? 18 : 0,
                                          height: 2.5,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF111111),
                                            borderRadius: BorderRadius.circular(2),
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
                    ],
                  ),
                ),
              ),

              // 4) 左下角地图引擎水印徽标
              Positioned(
                left: 12,
                bottom: 76,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('智能地图 ', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF2563EB))),
                      Text('V20', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Color(0xFF475569))),
                    ],
                  ),
                ),
              ),

              // 5) 底部横滑景点详情白卡
              Positioned(
                left: 10,
                right: 0,
                bottom: 10,
                height: 60,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(right: 12),
                  itemCount: pois.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final poi = pois[idx];
                    return GestureDetector(
                      onTap: () => _openRouteNavigationSheet(context, poi.$1, poi.$5),
                      child: Container(
                        width: 215,
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.96),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 2))],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: poi.$3),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              alignment: Alignment.center,
                              child: Text(poi.$4, style: const TextStyle(fontSize: 20)),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    poi.$1,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    poi.$2,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),

        // ==================== 2. 热门地区快速切换条（郑州 / 上海 / 杭州莫干山 / 北京怀柔 / 成都青城山） ====================
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                const Text('推荐地区：', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF6B7280))),
                for (final entry in _kRegionPresets.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _regionKey = entry.key;
                        _selectedTab = 1;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: _regionKey == entry.key ? const Color(0xFFE8F1FF) : const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: _regionKey == entry.key ? const Color(0xFF0F6CF2) : Colors.transparent,
                            width: 0.9,
                          ),
                        ),
                        child: Text(
                          entry.value.cityShort,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: _regionKey == entry.key ? FontWeight.w700 : FontWeight.w500,
                            color: _regionKey == entry.key ? const Color(0xFF0F6CF2) : const Color(0xFF4B5563),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),

        // ==================== 3. 1:1 复刻红框区域：景点好评榜 + 评价数 + 「团」折扣门票白卡 ====================
        for (int i = 0; i < preset.scenicDealCards.length; i++) ...[
          _DoubaoScenicSpotDealCard(
            spot: preset.scenicDealCards[i],
            onTap: () => _openScenicSpotDealSheet(context, preset.scenicDealCards[i]),
          ),
          if (i < preset.scenicDealCards.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _DoubaoScenicSpotDealCard extends StatelessWidget {
  const _DoubaoScenicSpotDealCard({
    required this.spot,
    required this.onTap,
  });

  final _ScenicSpotDealItem spot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFECEFF4)),
          boxShadow: const [
            BoxShadow(color: Color(0x0A000000), blurRadius: 8, offset: Offset(0, 2)),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 左侧 80x80 实景风格风景微缩图（蓝天草甸骏马 / 绿博花门 / 水乡小船 / 长城竹海）
            _ScenicThumbnailArtwork(theme: spot.artTheme),
            const SizedBox(width: 12),

            // 右侧景点名 + 榜单徽章 + 评价数 + 2 条「团」优惠门票行
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          spot.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15.2,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF111111),
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(Icons.chevron_right_rounded, size: 17, color: Color(0xFF9CA3AF)),
                    ],
                  ),
                  const SizedBox(height: 5),

                  // 暖金好评榜标签 + 灰底人群标签
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF6E5),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          spot.rankBadge,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFB86E00),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F4F7),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          spot.audienceTag,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF4E5969),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),

                  Text(
                    spot.reviewCountText,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                  ),
                  const SizedBox(height: 6),

                  // 团购折扣门票行（红底「团」字标 + 红字价格 + 折扣 + 套餐标题）
                  for (int idx = 0; idx < spot.deals.length; idx++) ...[
                    if (idx > 0) const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          width: 15,
                          height: 15,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF4D4F),
                            borderRadius: BorderRadius.circular(3.5),
                          ),
                          child: const Text(
                            '团',
                            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white, height: 1.0),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          spot.deals[idx].$1,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFF53F3F),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          spot.deals[idx].$2,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFFF53F3F),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            spot.deals[idx].$3,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.2,
                              color: Color(0xFF374151),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScenicThumbnailArtwork extends StatelessWidget {
  const _ScenicThumbnailArtwork({required this.theme});
  final String theme;

  @override
  Widget build(BuildContext context) {
    final (skyTop, skyBottom, hillColor, emojiMain, badgeText) = switch (theme) {
      'meadow_horses' => (const Color(0xFF60A5FA), const Color(0xFFBAE6FD), const Color(0xFF4ADE80), '🐎', '高山草甸'),
      'green_arch' => (const Color(0xFF93C5FD), const Color(0xFFE0F2FE), const Color(0xFF22C55E), '🌿', '绿博园'),
      'water_town' => (const Color(0xFF7DD3FC), const Color(0xFFE0F2FE), const Color(0xFF10B981), '🛶', '江南水乡'),
      'great_wall' => (const Color(0xFFFDBA74), const Color(0xFFFEF3C7), const Color(0xFFD97706), '🧱', '长城秋色'),
      'bamboo_mountain' => (const Color(0xFF6EE7B7), const Color(0xFFD1FAE5), const Color(0xFF059669), '🎋', '竹海飞瀑'),
      _ => (const Color(0xFF60A5FA), const Color(0xFFDBEAFE), const Color(0xFF16A34A), '🌲', '森林湿地'),
    };

    return Container(
      width: 80,
      height: 80,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [skyTop, skyBottom],
        ),
      ),
      child: Stack(
        children: [
          // 白云点缀
          Positioned(
            left: 10,
            top: 10,
            child: Container(
              width: 24,
              height: 9,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          // 远山草甸弧形坡地
          Positioned(
            left: -12,
            right: -12,
            bottom: -14,
            child: Container(
              height: 46,
              decoration: BoxDecoration(
                color: hillColor,
                borderRadius: const BorderRadius.vertical(top: Radius.elliptical(90, 32)),
              ),
            ),
          ),
          // 中心景致图标
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(emojiMain, style: const TextStyle(fontSize: 26)),
            ),
          ),
          // 底部半透明地标小字
          Positioned(
            left: 4,
            right: 4,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 1.5),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.32),
                borderRadius: BorderRadius.circular(4),
              ),
              alignment: Alignment.center,
              child: Text(
                badgeText,
                style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapPoiBubble extends StatelessWidget {
  const _MapPoiBubble({required this.emoji, required this.label});
  final String emoji;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(8),
        boxShadow: const [BoxShadow(color: Color(0x18000000), blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 11)),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF1F2937))),
        ],
      ),
    );
  }
}

class _MapNumberPin extends StatelessWidget {
  const _MapNumberPin({required this.number});
  final String number;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF1AA0F3), width: 2.2),
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 4)],
      ),
      alignment: Alignment.center,
      child: Text(
        number,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF0369A1)),
      ),
    );
  }
}

class _DoubaoRoadMapPainter extends CustomPainter {
  const _DoubaoRoadMapPainter({
    required this.mode,
    this.watermarks = const ('荥阳市', '新密市'),
  });
  final int mode;
  final (String, String) watermarks;

  @override
  void paint(Canvas canvas, Size size) {
    // 地图浅灰底与高速网格路网
    final roadPaint = Paint()
      ..color = const Color(0xFFDCE2EA)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    for (double x = 24; x < size.width; x += 46) {
      canvas.drawLine(Offset(x, 0), Offset(x - 18, size.height), roadPaint);
    }
    for (double y = 36; y < size.height; y += 38) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 12), roadPaint);
    }

    // 环城干道椭圆
    final ringPaint = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(size.width * 0.64, size.height * 0.36), width: 110, height: 68),
      ringPaint,
    );

    // 行政区浅色地名水印（荥阳市 / 新密市）
    void drawLabel(String text, Offset pos) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8), fontWeight: FontWeight.w600),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos);
    }

    drawLabel(watermarks.$1, Offset(size.width * 0.36, 56));
    drawLabel(watermarks.$2, Offset(size.width * 0.41, 184));

    // 绘制亮蓝行程导航路线（#1AA0F3）
    final routeBorderPaint = Paint()
      ..color = const Color(0xFF0284C7)
      ..strokeWidth = 9.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final routeFillPaint = Paint()
      ..color = const Color(0xFF22A6F5)
      ..strokeWidth = 7.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    if (mode == 1 || mode == 0) {
      final path1 = Path()
        ..moveTo(size.width * 0.72, 95)
        ..cubicTo(
          size.width * 0.56,
          92,
          size.width * 0.62,
          148,
          size.width * 0.48,
          174,
        )
        ..cubicTo(
          size.width * 0.38,
          190,
          size.width * 0.33,
          155,
          size.width * 0.24,
          164,
        );
      canvas.drawPath(path1, routeBorderPaint);
      canvas.drawPath(path1, routeFillPaint);
    }

    if (mode == 2 || mode == 0) {
      final altPaint = Paint()
        ..color = mode == 0 ? const Color(0xFF10B981) : const Color(0xFF22A6F5)
        ..strokeWidth = 7.0
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      final path2 = Path()
        ..moveTo(size.width * 0.34, 122)
        ..quadraticBezierTo(size.width * 0.62, 136, size.width * 0.82, 156)
        ..quadraticBezierTo(size.width * 0.72, 92, size.width * 0.35, 90);
      canvas.drawPath(path2, altPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DoubaoRoadMapPainter oldDelegate) =>
      oldDelegate.mode != mode || oldDelegate.watermarks != watermarks;
}

/// `@云电脑` 富输出 1：千元降噪耳机对比表格卡
class CloudPcHeadphoneTableCard extends StatelessWidget {
  const CloudPcHeadphoneTableCard({super.key});

  static const _rows = [
    ('Sony LinkBuds S', '¥899', '40dB 自适应', '4.8g 超轻', '6h / 20h', '通勤久戴无感首选'),
    ('小米 Buds 5 Pro', '¥1,099', '55dB 宽频深降', '5.1g 适中', '8h / 38h', '安卓生态全能旗舰'),
    ('声阔 Liberty 4 NC', '¥599', '50dB 强效隔音', '5.3g 稳固', '10h / 50h', '差旅长续航性价比'),
    ('Bose QC Earbuds II', '¥1,149', '消噪标杆级', '6.2g 贴耳', '6h / 24h', '飞机高铁重度降噪'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 36,
          dataRowMinHeight: 38,
          dataRowMaxHeight: 44,
          columnSpacing: 16,
          horizontalMargin: 6,
          columns: const [
            DataColumn(label: Text('型号', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5))),
            DataColumn(label: Text('参考价', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5))),
            DataColumn(label: Text('降噪能力', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5))),
            DataColumn(label: Text('单耳重', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5))),
            DataColumn(label: Text('续航', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5))),
            DataColumn(label: Text('适合场景', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5))),
          ],
          rows: [
            for (final r in _rows)
              DataRow(
                cells: [
                  DataCell(Text(r.$1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                  DataCell(Text(r.$2, style: const TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w800, fontSize: 12))),
                  DataCell(Text(r.$3, style: const TextStyle(fontSize: 12))),
                  DataCell(Text(r.$4, style: const TextStyle(fontSize: 12))),
                  DataCell(Text(r.$5, style: const TextStyle(fontSize: 12))),
                  DataCell(Text(r.$6, style: const TextStyle(fontSize: 12, color: Color(0xFF1D6FE8), fontWeight: FontWeight.w600))),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// `@云电脑` 富输出 2：黄金市场近一年趋势调研文档卡
class CloudPcGoldResearchCard extends StatelessWidget {
  const CloudPcGoldResearchCard({super.key});

  @override
  Widget build(BuildContext context) {
    const quarters = [
      ('2026 Q1', 0.62, '¥532/g'),
      ('2026 Q2', 0.75, '¥568/g'),
      ('2026 Q3', 0.88, '¥602/g'),
      ('2026 Q4', 0.96, '¥626/g'),
    ];

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.description_rounded, size: 17, color: Color(0xFFD97706)),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  '黄金市场近一年趋势深度调研.md（云电脑已归档）',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF92400E)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final q in quarters)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(width: 58, child: Text(q.$1, style: const TextStyle(fontSize: 11.5, color: Color(0xFF78350F)))),
                  Expanded(
                    child: Container(
                      height: 9,
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: q.$2,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFD97706),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(q.$3, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF78350F))),
                ],
              ),
            ),
          const SizedBox(height: 6),
          const Text(
            '核心结论：全球央行持续增持 + 降息周期共振支撑金价中枢；建议采用黄金 ETF 定投替代高工费金饰。',
            style: TextStyle(fontSize: 12, color: Color(0xFF78350F), height: 1.4),
          ),
        ],
      ),
    );
  }
}

/// `@云电脑` 富输出 3：网页版《贪吃蛇小游戏》卡片（点击「打开网页直接玩」即可在应用内畅玩！）
class CloudPcSnakeGameCard extends StatelessWidget {
  const CloudPcSnakeGameCard({super.key});

  void _openPlayableSnakeDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => const _PlayableSnakeGameDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF22C55E)),
            ),
            alignment: Alignment.center,
            child: const Text('🐍', style: TextStyle(fontSize: 25)),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'snake_web_game.html',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                SizedBox(height: 3),
                Text(
                  'Linux 云电脑已启动 Web 服务 · 键盘/触屏双操控',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => _openPlayableSnakeDialog(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                '▶ 打开网页玩',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF052E16)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayableSnakeGameDialog extends StatefulWidget {
  const _PlayableSnakeGameDialog();

  @override
  State<_PlayableSnakeGameDialog> createState() => _PlayableSnakeGameDialogState();
}

class _PlayableSnakeGameDialogState extends State<_PlayableSnakeGameDialog> {
  static const int _gridSize = 15;
  final math.Random _rnd = math.Random();
  List<math.Point<int>> _snake = [const math.Point(7, 7), const math.Point(6, 7), const math.Point(5, 7)];
  math.Point<int> _dir = const math.Point(1, 0);
  late math.Point<int> _food;
  int _score = 0;
  bool _gameOver = false;
  Timer? _timer;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _spawnFood();
    _startLoop();
  }

  void _startLoop() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 210), (_) => _tick());
  }

  void _spawnFood() {
    while (true) {
      final candidate = math.Point(_rnd.nextInt(_gridSize), _rnd.nextInt(_gridSize));
      if (!_snake.contains(candidate)) {
        _food = candidate;
        break;
      }
    }
  }

  void _changeDir(math.Point<int> next) {
    if (_dir.x + next.x == 0 && _dir.y + next.y == 0) return;
    setState(() => _dir = next);
  }

  void _tick() {
    if (_gameOver || !mounted) return;
    final head = _snake.first;
    final nextHead = math.Point(
      (head.x + _dir.x + _gridSize) % _gridSize,
      (head.y + _dir.y + _gridSize) % _gridSize,
    );
    if (_snake.contains(nextHead)) {
      setState(() => _gameOver = true);
      return;
    }
    setState(() {
      _snake.insert(0, nextHead);
      if (nextHead == _food) {
        _score += 10;
        _spawnFood();
      } else {
        _snake.removeLast();
      }
    });
  }

  void _restart() {
    setState(() {
      _snake = [const math.Point(7, 7), const math.Point(6, 7), const math.Point(5, 7)];
      _dir = const math.Point(1, 0);
      _score = 0;
      _gameOver = false;
      _spawnFood();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF0F172A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: KeyboardListener(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: (ev) {
          if (ev is KeyDownEvent) {
            if (ev.logicalKey == LogicalKeyboardKey.arrowUp) _changeDir(const math.Point(0, -1));
            if (ev.logicalKey == LogicalKeyboardKey.arrowDown) _changeDir(const math.Point(0, 1));
            if (ev.logicalKey == LogicalKeyboardKey.arrowLeft) _changeDir(const math.Point(-1, 0));
            if (ev.logicalKey == LogicalKeyboardKey.arrowRight) _changeDir(const math.Point(1, 0));
          }
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Text('🐍 云电脑 · 贪吃蛇网页版', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                    const Spacer(),
                    Text('得分 $_score', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF4ADE80))),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF334155)),
                    ),
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _gridSize * _gridSize,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: _gridSize),
                      itemBuilder: (_, idx) {
                        final p = math.Point(idx % _gridSize, idx ~/ _gridSize);
                        final isHead = p == _snake.first;
                        final isBody = _snake.contains(p);
                        final isFood = p == _food;
                        return Container(
                          margin: const EdgeInsets.all(1),
                          decoration: BoxDecoration(
                            color: isHead
                                ? const Color(0xFF4ADE80)
                                : isBody
                                    ? const Color(0xFF16A34A)
                                    : isFood
                                        ? const Color(0xFFF97316)
                                        : Colors.transparent,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_gameOver)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GestureDetector(
                      onTap: _restart,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                        decoration: BoxDecoration(color: const Color(0xFF22C55E), borderRadius: BorderRadius.circular(999)),
                        child: const Text('游戏结束 · 点击重开', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF052E16))),
                      ),
                    ),
                  ),
                // 触屏十字方向键（兼容手机与电脑鼠标点击）
                Column(
                  children: [
                    _DpadBtn(icon: Icons.keyboard_arrow_up_rounded, onTap: () => _changeDir(const math.Point(0, -1))),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _DpadBtn(icon: Icons.keyboard_arrow_left_rounded, onTap: () => _changeDir(const math.Point(-1, 0))),
                        const SizedBox(width: 34),
                        _DpadBtn(icon: Icons.keyboard_arrow_right_rounded, onTap: () => _changeDir(const math.Point(1, 0))),
                      ],
                    ),
                    _DpadBtn(icon: Icons.keyboard_arrow_down_rounded, onTap: () => _changeDir(const math.Point(0, 1))),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DpadBtn extends StatelessWidget {
  const _DpadBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 36,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: const Color(0xFF334155),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: Colors.white, size: 24),
      ),
    );
  }
}

/// 1:1 像素级复刻豆包截图 2：《云电脑》详情页（设备名称 + Linux/2vCPU/4GB/1024GB + 「你可以这样问」3 张 @云电脑 卡片）
class CloudComputerDetailScreen extends StatelessWidget {
  const CloudComputerDetailScreen({super.key});

  static const List<String> _prompts = [
    '想买个一千块左右的降噪耳机，帮我挑几款，做个表格对比',
    '帮我调研下黄金市场近一年的趋势，整理成文档',
    '帮我做个贪吃蛇小游戏，打开网页就能玩',
  ];

  void _runCloudPcPrompt(BuildContext context, SamesoulAppState state, String prompt) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    state.setTab(0);
    state.sendChatMessage('@云电脑 $prompt');
    showSamesoulToast(context, '💻 已调度 Linux 云电脑执行并输出结果');
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F7FA),
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left_rounded, size: 28, color: Color(0xFF111111)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 36),
            children: [
              // 顶部蓝色圆弧装饰条 + 居中大标题「云电脑」
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1D6FE8),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Center(
                child: Text(
                  '云电脑',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
                ),
              ),
              const SizedBox(height: 24),

              // Card 1: 设备名称 — 云电脑
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('设备名称', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF111111))),
                    Text('云电脑', style: TextStyle(fontSize: 16, color: Color(0xFF8C919B))),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Card 2: 系统 Linux / 处理器 2 vCPU / 内存 4 GB / 存储 1024 GB
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Column(
                  children: [
                    _SpecRow(label: '系统', value: 'Linux'),
                    Divider(height: 1, color: Color(0xFFF2F3F6)),
                    _SpecRow(label: '处理器', value: '2 vCPU'),
                    Divider(height: 1, color: Color(0xFFF2F3F6)),
                    _SpecRow(label: '内存', value: '4 GB'),
                    Divider(height: 1, color: Color(0xFFF2F3F6)),
                    _SpecRow(label: '存储', value: '1024 GB'),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Section: 你可以这样问（1:1 复刻冰蓝圆角底框 + 3 张白底 @云电脑 卡片 + 右侧圆形 → 按钮）
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 10),
                child: Text('你可以这样问', style: TextStyle(fontSize: 14, color: Color(0xFF8C919B), fontWeight: FontWeight.w500)),
              ),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1FB),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    for (int i = 0; i < _prompts.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () => _runCloudPcPrompt(context, state, _prompts[i]),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: RichText(
                                  text: TextSpan(
                                    style: const TextStyle(fontSize: 15.5, height: 1.48, color: Color(0xFF111111), fontWeight: FontWeight.w500),
                                    children: [
                                      const TextSpan(
                                        text: '@云电脑 ',
                                        style: TextStyle(color: Color(0xFF1D6FE8), fontWeight: FontWeight.w700),
                                      ),
                                      TextSpan(text: _prompts[i]),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                width: 32,
                                height: 32,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFF3F4F6),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.arrow_forward_rounded, size: 17, color: Color(0xFF111111)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 17),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF111111))),
          Text(value, style: const TextStyle(fontSize: 16, color: Color(0xFF8C919B))),
        ],
      ),
    );
  }
}

/// 差旅/旅行机票与安静高分酒店实时比价卡片（支持多航线切换、一键锁价送门禁）
class CloudPcFlightHotelCard extends StatefulWidget {
  const CloudPcFlightHotelCard({super.key});

  @override
  State<CloudPcFlightHotelCard> createState() => _CloudPcFlightHotelCardState();
}

class _CloudPcFlightHotelCardState extends State<CloudPcFlightHotelCard> {
  int _routeIdx = 0;

  static const _routes = [
    (
      tab: '上海 ⇄ 北京',
      flights: [
        ('✈️ 东航 MU5103 · 09:00 虹桥T2→首都T2', '宽体 A350 · 准点率 95%', '¥680', '7.1折 直营底价'),
        ('🚄 复兴号 G2 · 09:00 虹桥→北京南 (4h18m)', '二等静音车厢 · 市区直达', '¥662', '商务高性价比'),
      ],
      hotels: [
        ('北京国贸大酒店 / 嘉里公寓静谧房', '4.9分 · 双层隔音高区 · 18:00前免费取消', '¥920/晚', '比OTA省 ¥140'),
        ('北京三里屯通盈中心洲际（内庭安静房）', '4.8分 · 地铁步行3分钟 · 含双早+延迟退房', '¥860/晚', '协议特惠'),
      ],
    ),
    (
      tab: '上海 ⇄ 深圳',
      flights: [
        ('✈️ 深航 ZH9502 · 09:35 虹桥T2→宝安T3', '含20kg行李 · 准点率 93%', '¥620', '5.8折 早鸟特惠'),
        ('✈️ 南航 CZ3582 · 19:15 虹桥T2→宝安T3', '晚班错峰 · 宽体机舒适排', '¥540', '4.9折 历史低位'),
      ],
      hotels: [
        ('深圳南山科技园木棉花酒店（高区静谧房）', '4.9分 · 书香安静零临街 · 入住日18点前免损退', '¥698/晚', '比均价省 ¥110'),
        ('深圳福田中心亚朵 S 酒店（深睡零压房）', '4.8分 · 独立慢回弹枕 · 免费夜宵与熨衣', '¥569/晚', '差旅严选'),
      ],
    ),
    (
      tab: '上海 ⇄ 成都',
      flights: [
        ('✈️ 川航 3U8962 · 10:15 虹桥T2→双流T1', '直飞双流近市区 · 准点率 94%', '¥730', '6.2折 避开天府远途'),
        ('✈️ 国航 CA4502 · 14:10 浦东T2→双流T2', '午后从容出发 · 宽体执飞', '¥645', '5.5折 错峰优选'),
      ],
      hotels: [
        ('成都太古里博舍周边·钓鱼台精品内院房', '4.9分 · 庭院竹林极静 · 免费取消窗口保护', '¥880/晚', '比平日省 ¥165'),
        ('成都高新金融城希尔顿欢朋（高楼层静音房）', '4.8分 · 商务动线顺畅 · 含双早+免费停车', '¥498/晚', '高口碑之选'),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final cur = _routes[_routeIdx];

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 顶部航线切换胶囊
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (int i = 0; i < _routes.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => setState(() => _routeIdx = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: _routeIdx == i ? const Color(0xFF1D6FE8) : Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _routeIdx == i ? const Color(0xFF1D6FE8) : const Color(0xFFD1D5DB),
                        ),
                      ),
                      child: Text(
                        _routes[i].tab,
                        style: TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w700,
                          color: _routeIdx == i ? Colors.white : const Color(0xFF374151),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '航班 / 高铁实时底价对比',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
          ),
          const SizedBox(height: 6),
          for (final f in cur.flights)
            Container(
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(f.$1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
                        const SizedBox(height: 2),
                        Text(f.$2, style: const TextStyle(fontSize: 11.5, color: Color(0xFF6B7280))),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(f.$3, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFFDC2626))),
                      Text(f.$4, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF059669))),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          const Text(
            '高分安静酒店（已剔除临街与装修异味差评）',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
          ),
          const SizedBox(height: 6),
          for (final h in cur.hotels)
            Container(
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('🏨 ${h.$1}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
                        const SizedBox(height: 2),
                        Text(h.$2, style: const TextStyle(fontSize: 11.5, color: Color(0xFF6B7280))),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(h.$3, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF1D6FE8))),
                      Text(h.$4, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFFD97706))),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    state.approvals.insert(
                      0,
                      ApprovalItem(
                        id: 'ap_trip_${DateTime.now().millisecondsSinceEpoch}',
                        title: '差旅锁价预审：${cur.tab}（${cur.flights.first.$1} + ${cur.hotels.first.$1}）',
                        source: '由差旅比价引擎自动锁免费取消底价单',
                        gateTag: '对外预订扣费门禁 · 等你点头',
                        draftPreview: '交通：${cur.flights.first.$1}（${cur.flights.first.$3}）\n住宿：${cur.hotels.first.$1}（${cur.hotels.first.$3}，入住日18:00前免费取消）',
                      ),
                    );
                    state.setTab(2);
                    showSamesoulToast(context, '✓ 已锁定底价并送入「今日 → Sentinel 门禁」待确认');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1D6FE8),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      '一键锁底价（送门禁确认）',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () {
                  state.addSandboxWatchTask('每 30 分钟巡检 · ${cur.tab} 机酒降价退差提醒');
                  showSamesoulToast(context, '🕒 已加入后台每 30 分钟降价自动盯盘');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFD1D5DB)),
                  ),
                  child: const Text(
                    '开启降价提醒',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF374151)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 手机系统闹钟 & 日历预定卡片（全套打通：Android 原生闹钟 + iOS EventKit 日历/快捷指令 + Web .ics / webcal 订阅）
class PhoneAlarmBookingCard extends StatefulWidget {
  const PhoneAlarmBookingCard({super.key, required this.item});
  final PhoneReminderItem item;

  @override
  State<PhoneAlarmBookingCard> createState() => _PhoneAlarmBookingCardState();
}

class _PhoneAlarmBookingCardState extends State<PhoneAlarmBookingCard> {
  String? _statusBanner;
  bool _synced = false;
  bool _busy = false;

  Future<void> _handleWriteAlarm() async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await PhoneReminderBridge.setPhoneAlarm(widget.item);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _synced = res.ok || _synced;
      _statusBanner = res.message;
    });
    showSamesoulToast(context, res.ok ? '✓ ${res.message}' : '⚠ ${res.message}');
  }

  Future<void> _handleWriteCalendar() async {
    if (_busy) return;
    setState(() => _busy = true);
    final state = SamesoulScope.of(context);
    final res = await PhoneReminderBridge.addToPhoneCalendar(
      widget.item,
      backendBaseUrl: state.backendBaseUrl,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _synced = res.ok || _synced;
      _statusBanner = res.message;
    });
    showSamesoulToast(context, res.ok ? '✓ ${res.message}' : '⚠ ${res.message}');
  }

  void _showSubscribeSheet() {
    final state = SamesoulScope.of(context);
    final webcalUrl = PhoneReminderBridge.buildSubscriptionWebcalUrl(state.backendBaseUrl);
    final httpUrl = '${state.backendBaseUrl.replaceAll(RegExp(r'/+$'), '')}/v1/calendar/samesoul.ics';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4.5,
                decoration: BoxDecoration(
                  color: const Color(0xFFD1D5DB),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              '手机自动同步订阅（一次绑定，永久生效）',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF111111)),
            ),
            const SizedBox(height: 6),
            const Text(
              '绑定后，以后你在电脑或网页对小同说的每一个闹钟与开会提醒，都会自动同步进手机系统「日历」并按时响铃：',
              style: TextStyle(fontSize: 13, color: Color(0xFF4B5563), height: 1.45),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F6FB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFDBE5F5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '个人日历订阅源 (webcal / .ics)',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF1D6FE8)),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    webcalUrl,
                    style: const TextStyle(fontSize: 12, fontFamily: 'monospace', color: Color(0xFF1F2937)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              '• iPhone：设置 → 日历 → 账户 → 添加账户 → 其他 → 添加已订阅的日历 → 粘贴上方链接\n'
              '• 安卓手机：安装 Samesoul 安卓 App 可直接静默写系统「时钟」闹钟；或通过系统日历/Google 日历导入 .ics\n'
              '• iPhone 系统「时钟」快捷指令（可选 2 步）：新建名为「Samesoul设闹钟」的快捷指令 → 按“|”拆分输入文本 → 调用「创建闹钟」',
              style: TextStyle(fontSize: 12, color: Color(0xFF6B7280), height: 1.55),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: webcalUrl));
                      Navigator.pop(ctx);
                      showSamesoulToast(context, '✓ 已复制手机日历订阅地址');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      decoration: BoxDecoration(
                        color: const Color(0xFF111827),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        '复制 webcal 订阅地址',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () {
                    PhoneReminderBridge.openSubscriptionLink(httpUrl);
                    Navigator.pop(ctx);
                    showSamesoulToast(context, '✓ 已拉起 .ics 全量日历订阅文件');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: const Text(
                      '下载全量 .ics',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF1D6FE8)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final isNative = PhoneReminderBridge.isNativeAndroid || PhoneReminderBridge.isNativeIos;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF8FAFF), Color(0xFFEEF4FF)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD7E5FA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFF1D6FE8),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  item.isAlarm ? Icons.alarm_rounded : Icons.event_available_rounded,
                  size: 19,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Color(0xFF111827)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.repeatLabel,
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Text(
                item.timeText,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF111827),
                  letterSpacing: -0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _synced || isNative ? const Color(0xFFECFDF5) : Colors.white.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _synced || isNative ? const Color(0xFFA7F3D0) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _synced || isNative ? Icons.check_circle_rounded : Icons.phone_iphone_rounded,
                  size: 14,
                  color: _synced || isNative ? const Color(0xFF059669) : const Color(0xFF475569),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _statusBanner ??
                        (isNative
                            ? '已自动调用本机系统通道同步闹钟/日历，也可点下方按钮再次确认'
                            : '支持写入 Android 系统时钟、iPhone 日历/快捷指令，或跨端 .ics 同步'),
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: _synced || isNative ? const Color(0xFF047857) : const Color(0xFF475569),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: _handleWriteAlarm,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1D6FE8),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _busy ? '同步中…' : '写入手机闹钟',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: GestureDetector(
                  onTap: _handleWriteCalendar,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      '写入手机日历 (.ics)',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF1F2937)),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          GestureDetector(
            onTap: _showSubscribeSheet,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: const Text(
                '📲 订阅手机日历（绑定一次，电脑说提醒手机自动响）',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF1D6FE8)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
