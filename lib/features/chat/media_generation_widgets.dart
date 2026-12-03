import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/state/app_state.dart';
import '../../core/utils/web_video_view.dart';
import '../../shared/widgets/samesoul_widgets.dart';
import '../memory/muse_resource_library_screen.dart';

/// 聊天流中的独立圆角图片 / 可播放视频气泡组件（1:1 复刻截图 1 水彩萌宠插画卡 & 截图 3 大女主带 ▶ 视频卡）
class GeneratedMediaChatCard extends StatefulWidget {
  const GeneratedMediaChatCard({
    super.key,
    required this.item,
  });

  final GeneratedMediaItem item;

  @override
  State<GeneratedMediaChatCard> createState() => _GeneratedMediaChatCardState();
}

class _GeneratedMediaChatCardState extends State<GeneratedMediaChatCard> with SingleTickerProviderStateMixin {
  AnimationController? _playCtrl;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    if (widget.item.isVideo) {
      _playCtrl = AnimationController(
        vsync: this,
        duration: Duration(seconds: widget.item.durationSeconds.clamp(3, 15)),
      )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() => _isPlaying = false);
          }
        });
    }
  }

  @override
  void dispose() {
    _playCtrl?.dispose();
    super.dispose();
  }

  void _togglePlayOrOpen() {
    if (!widget.item.isVideo) {
      showGeneratedMediaLightbox(context, widget.item);
      return;
    }
    final ctrl = _playCtrl!;
    if (_isPlaying) {
      ctrl.stop();
      setState(() => _isPlaying = false);
    } else {
      if (ctrl.value >= 0.99) ctrl.reset();
      ctrl.forward();
      setState(() => _isPlaying = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    final item = widget.item;
    final isVideo = item.isVideo;
    final isLandscape = item.ratio == '16:9' || item.ratio == '21:9' || item.ratio == '4:3';
    final cardW = isVideo ? (isLandscape ? 268.0 : 236.0) : 254.0;
    final cardH = isVideo ? (isLandscape ? 168.0 : 256.0) : 178.0;

    // 1. 已有真实云端/本地落盘 MP4 视频流：直接内嵌 HTML5 <video> 原生有声播放器！
    if (item.hasPlayableVideoUrl) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: cardW,
            height: cardH,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFF0E1117),
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(color: Color(0x18000000), blurRadius: 12, offset: Offset(0, 4)),
              ],
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                buildPlatformVideoPlayer(
                  videoUrl: item.networkUrl!,
                  posterUrl: item.lastFrameUrl,
                  autoPlay: false,
                  showControls: true,
                  borderRadius: 20,
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: GestureDetector(
                    onTap: () => showGeneratedMediaLightbox(context, item),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.fullscreen_rounded, size: 17, color: Colors.white),
                    ),
                  ),
                ),
                if (item.isDraft)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.56),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: const Text(
                        '480p 样片',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (item.isDraft) ...[
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () {
                state.promoteDraftVideoItem(item);
                showSamesoulToast(context, '已提交 720p 正式高清版渲染任务');
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.hd_outlined, size: 15, color: Color(0xFF111827)),
                    SizedBox(width: 5),
                    Text(
                      '确认样片 · 转 720p 高清正式版',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF111827)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      );
    }

    return GestureDetector(
      onTap: item.isPendingTask ? null : _togglePlayOrOpen,
      onLongPress: () => showGeneratedMediaLightbox(context, item),
      child: Container(
        width: cardW,
        height: cardH,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(color: Color(0x16000000), blurRadius: 12, offset: Offset(0, 4)),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (isVideo && _playCtrl != null)
              AnimatedBuilder(
                animation: _playCtrl!,
                builder: (context, _) {
                  final t = _playCtrl!.value;
                  final scale = _isPlaying ? (1.0 + 0.08 * math.sin(t * math.pi)) : 1.0;
                  return Transform.scale(
                    scale: scale,
                    child: MediaPresetCanvas(
                      item: item,
                      animProgress: _isPlaying ? t : 0.0,
                    ),
                  );
                },
              )
            else
              MediaPresetCanvas(item: item),

            // 2. Seedance 2.5 排队 / 渲染中实时异步覆盖层
            if (item.isPendingTask)
              Container(
                color: Colors.black.withValues(alpha: 0.48),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.6,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      item.status == 'running' ? 'Seedance 2.5 渲染中...' : 'Seedance 2.5 排队中...',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.resolution ?? "720p"} · ${item.hasAudio ? "有声双声道" : "无声"} · 完成后自动播放',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11, color: Colors.white70),
                    ),
                  ],
                ),
              )
            else if (item.status == 'failed' && item.errorMessage != null)
              Positioned(
                left: 8,
                right: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    item.errorMessage!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10.5, color: Colors.white, height: 1.3),
                  ),
                ),
              )
            // 3. 本地预设视频播放按钮 & 进度条
            else if (isVideo) ...[
              if (!_isPlaying)
                Center(
                  child: Container(
                    width: 54,
                    height: 54,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      size: 46,
                      color: Colors.white,
                      shadows: [
                        Shadow(color: Color(0x55000000), blurRadius: 10, offset: Offset(0, 2)),
                      ],
                    ),
                  ),
                ),

              Positioned(
                top: 8,
                right: 8,
                child: GestureDetector(
                  onTap: () => showGeneratedMediaLightbox(context, item),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.36),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.fullscreen_rounded, size: 17, color: Colors.white),
                  ),
                ),
              ),

              if (_isPlaying && _playCtrl != null)
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 8,
                  child: AnimatedBuilder(
                    animation: _playCtrl!,
                    builder: (context, _) {
                      final sec = (_playCtrl!.value * item.durationSeconds).ceil();
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '00:${sec.toString().padLeft(2, '0')} / 00:${item.durationSeconds.toString().padLeft(2, '0')}',
                                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.white),
                              ),
                              const Text(
                                '点击暂停',
                                style: TextStyle(fontSize: 10, color: Colors.white70),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: _playCtrl!.value,
                              minHeight: 3,
                              backgroundColor: Colors.white24,
                              valueColor: const AlwaysStoppedAnimation(Colors.white),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 资料库「影音内容」三列宫格方形缩略图（1:1 复刻截图 2：图片直接展示，视频居中叠加纯白 ▶ 三角）
class MediaGallerySquareTile extends StatelessWidget {
  const MediaGallerySquareTile({
    super.key,
    required this.item,
  });

  final GeneratedMediaItem item;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => showGeneratedMediaLightbox(context, item),
      child: Stack(
        fit: StackFit.expand,
        children: [
          MediaPresetCanvas(item: item, isCompactSquare: true),
          if (item.isVideo)
            const Center(
              child: Icon(
                Icons.play_arrow_rounded,
                size: 40,
                color: Colors.white,
                shadows: [
                  Shadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 2)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 多主题高精度画布渲染器（同时支持云端 URL 与零配置端侧生成主题）
class MediaPresetCanvas extends StatelessWidget {
  const MediaPresetCanvas({
    super.key,
    required this.item,
    this.animProgress = 0.0,
    this.isCompactSquare = false,
  });

  final GeneratedMediaItem item;
  final double animProgress;
  final bool isCompactSquare;

  @override
  Widget build(BuildContext context) {
    if (item.memoryBytes != null && item.memoryBytes!.isNotEmpty) {
      return Image.memory(
        item.memoryBytes!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildLocalArtwork(),
      );
    }
    final previewImgUrl = item.isVideo ? item.lastFrameUrl : item.networkUrl;
    if (previewImgUrl != null && previewImgUrl.isNotEmpty) {
      return Image.network(
        previewImgUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildLocalArtwork(),
      );
    }
    return _buildLocalArtwork();
  }

  Widget _buildLocalArtwork() {
    return switch (item.artPreset) {
      'cute_trio' => _CuteTrioWatercolorScene(compact: isCompactSquare),
      'empress_heroine' => _EmpressHeroineCinematicScene(progress: animProgress),
      'river_coat' => const _AtmosphericPortraitScene(
          bgColors: [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF334155)],
          accentGlow: Color(0xFFF59E0B),
          coatColor: Color(0xFF574C44),
          sceneTag: '江畔夜色',
          hasBridgeLights: false,
        ),
      'ancient_bridge_night' => const _AtmosphericPortraitScene(
          bgColors: [Color(0xFF172554), Color(0xFF1E3A8A), Color(0xFF451A03)],
          accentGlow: Color(0xFFFBBF24),
          coatColor: Color(0xFF4B3F35),
          sceneTag: '古桥灯火',
          hasBridgeLights: true,
        ),
      'vlog_soft' => _PortraitVlogVideoScene(
          bgColors: const [Color(0xFF2E262D), Color(0xFF4A3E47)],
          skinTone: const Color(0xFFF7DFD4),
          hairColor: const Color(0xFF1C1917),
          progress: animProgress,
        ),
      'vlog_sun' => _PortraitVlogVideoScene(
          bgColors: const [Color(0xFF443C38), Color(0xFF786B65)],
          skinTone: const Color(0xFFFBE5D8),
          hairColor: const Color(0xFF18181B),
          progress: animProgress,
        ),
      'beret_street' => _PortraitVlogVideoScene(
          bgColors: const [Color(0xFFD6CFC7), Color(0xFF9C9288)],
          skinTone: const Color(0xFFFCE7DC),
          hairColor: const Color(0xFF27272A),
          hasBeret: true,
          progress: animProgress,
        ),
      'family_festive' => _FestiveFamilyScene(progress: animProgress),
      'cyber_city' => _CyberSunsetScene(isCyber: true, progress: animProgress),
      _ => _CyberSunsetScene(isCyber: false, progress: animProgress),
    };
  }
}

/// 1:1 复刻截图 1：《治愈水彩 · 垂耳兔 + 戴蓝毛线帽小橘猫 + 抱松果小仓鼠》
class _CuteTrioWatercolorScene extends StatelessWidget {
  const _CuteTrioWatercolorScene({this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFFF7ED),
            Color(0xFFFDF2F8),
            Color(0xFFECFDF5),
          ],
        ),
      ),
      child: CustomPaint(
        painter: _CuteTrioPainter(compact: compact),
      ),
    );
  }
}

class _CuteTrioPainter extends CustomPainter {
  const _CuteTrioPainter({required this.compact});
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. 柔和淡紫与暖粉水彩云朵晕染
    final washPink = Paint()..color = const Color(0xFFFCE7F3).withValues(alpha: 0.7);
    final washBlue = Paint()..color = const Color(0xFFDBEAFE).withValues(alpha: 0.72);
    final washGreen = Paint()..color = const Color(0xFFD1FAE5).withValues(alpha: 0.75);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.5, h * 0.25), width: w * 0.85, height: h * 0.45), washPink);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.5, h * 0.82), width: w * 0.86, height: h * 0.30), washGreen);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.5, h * 0.86), width: w * 0.62, height: h * 0.18), washBlue);

    final stroke = Paint()
      ..color = const Color(0xFF4A3728)
      ..strokeWidth = compact ? 1.5 : 1.9
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // 2. 左上角弯月与软萌紫云朵
    final moonPaint = Paint()..color = const Color(0xFFFDE68A);
    canvas.drawCircle(Offset(w * 0.11, h * 0.14), h * 0.055, moonPaint);
    canvas.drawCircle(Offset(w * 0.13, h * 0.125), h * 0.045, Paint()..color = const Color(0xFFFFF7ED));

    void drawCloud(Offset c, double cw) {
      final cp = Paint()..color = const Color(0xFFEDE9FE);
      final r = Rect.fromCenter(center: c, width: cw, height: cw * 0.56);
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(cw)), cp);
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(cw)), stroke..strokeWidth = 1.3);
    }

    drawCloud(Offset(w * 0.28, h * 0.19), w * 0.14);
    drawCloud(Offset(w * 0.76, h * 0.23), w * 0.13);

    // 3. 中间主角：戴蓝色毛线球帽的小橘猫
    final catCenter = Offset(w * 0.50, h * 0.48);
    final catR = w * 0.155;
    final orangeFur = Paint()..color = const Color(0xFFFBBF77);
    final creamBelly = Paint()..color = const Color(0xFFFFFBEB);

    // 小橘猫身体
    final bodyRect = Rect.fromCenter(center: Offset(catCenter.dx, catCenter.dy + catR * 1.15), width: catR * 1.65, height: catR * 1.45);
    canvas.drawOval(bodyRect, orangeFur);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(catCenter.dx, catCenter.dy + catR * 1.2), width: catR * 0.95, height: catR * 0.95),
      creamBelly,
    );
    canvas.drawOval(bodyRect, stroke);

    // 猫耳朵
    final leftEar = Path()
      ..moveTo(catCenter.dx - catR * 0.85, catCenter.dy - catR * 0.35)
      ..lineTo(catCenter.dx - catR * 0.95, catCenter.dy - catR * 1.05)
      ..lineTo(catCenter.dx - catR * 0.32, catCenter.dy - catR * 0.78)
      ..close();
    final rightEar = Path()
      ..moveTo(catCenter.dx + catR * 0.85, catCenter.dy - catR * 0.35)
      ..lineTo(catCenter.dx + catR * 0.95, catCenter.dy - catR * 1.05)
      ..lineTo(catCenter.dx + catR * 0.32, catCenter.dy - catR * 0.78)
      ..close();
    canvas.drawPath(leftEar, orangeFur);
    canvas.drawPath(leftEar, stroke);
    canvas.drawPath(rightEar, orangeFur);
    canvas.drawPath(rightEar, stroke);

    // 猫头
    final headRect = Rect.fromCenter(center: catCenter, width: catR * 2.05, height: catR * 1.72);
    canvas.drawOval(headRect, orangeFur);
    canvas.drawOval(headRect, stroke);

    // 蓝色针织毛线球帽
    final hatPaint = Paint()..color = const Color(0xFF60A5FA);
    final hatRect = Rect.fromCenter(center: Offset(catCenter.dx, catCenter.dy - catR * 0.86), width: catR * 1.15, height: catR * 0.65);
    canvas.drawArc(hatRect, math.pi, math.pi, true, hatPaint);
    canvas.drawArc(hatRect, math.pi, math.pi, true, stroke);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(catCenter.dx, catCenter.dy - catR * 0.82), width: catR * 1.22, height: catR * 0.22),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xFF3B82F6),
    );
    canvas.drawCircle(Offset(catCenter.dx, catCenter.dy - catR * 1.22), catR * 0.17, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(catCenter.dx, catCenter.dy - catR * 1.22), catR * 0.17, stroke);

    // 猫咪大眼睛与腮红
    final eyePaint = Paint()..color = const Color(0xFF291D18);
    canvas.drawCircle(Offset(catCenter.dx - catR * 0.38, catCenter.dy + catR * 0.05), catR * 0.14, eyePaint);
    canvas.drawCircle(Offset(catCenter.dx + catR * 0.38, catCenter.dy + catR * 0.05), catR * 0.14, eyePaint);
    canvas.drawCircle(Offset(catCenter.dx - catR * 0.42, catCenter.dy), catR * 0.045, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(catCenter.dx + catR * 0.34, catCenter.dy), catR * 0.045, Paint()..color = Colors.white);
    final blush = Paint()..color = const Color(0xFFFDA4AF).withValues(alpha: 0.65);
    canvas.drawOval(Rect.fromCenter(center: Offset(catCenter.dx - catR * 0.62, catCenter.dy + catR * 0.24), width: catR * 0.32, height: catR * 0.16), blush);
    canvas.drawOval(Rect.fromCenter(center: Offset(catCenter.dx + catR * 0.62, catCenter.dy + catR * 0.24), width: catR * 0.32, height: catR * 0.16), blush);

    // 4. 左侧角色：抱胡萝卜的奶白垂耳兔
    final bunCenter = Offset(w * 0.21, h * 0.56);
    final bunR = w * 0.115;
    final bunPaint = Paint()..color = const Color(0xFFF5ECE0);
    // 垂耳
    canvas.drawOval(Rect.fromCenter(center: Offset(bunCenter.dx - bunR * 0.95, bunCenter.dy + bunR * 0.15), width: bunR * 0.55, height: bunR * 1.35), bunPaint);
    canvas.drawOval(Rect.fromCenter(center: Offset(bunCenter.dx + bunR * 0.95, bunCenter.dy + bunR * 0.15), width: bunR * 0.55, height: bunR * 1.35), bunPaint);
    // 兔身与头
    canvas.drawOval(Rect.fromCenter(center: Offset(bunCenter.dx, bunCenter.dy + bunR * 0.95), width: bunR * 1.45, height: bunR * 1.2), bunPaint);
    canvas.drawOval(Rect.fromCenter(center: bunCenter, width: bunR * 1.75, height: bunR * 1.45), bunPaint);
    canvas.drawOval(Rect.fromCenter(center: bunCenter, width: bunR * 1.75, height: bunR * 1.45), stroke);
    // 笑眯眯眼睛 + 怀抱小胡萝卜
    canvas.drawArc(Rect.fromCenter(center: Offset(bunCenter.dx - bunR * 0.35, bunCenter.dy), width: bunR * 0.32, height: bunR * 0.24), math.pi, math.pi, false, stroke);
    canvas.drawArc(Rect.fromCenter(center: Offset(bunCenter.dx + bunR * 0.35, bunCenter.dy), width: bunR * 0.32, height: bunR * 0.24), math.pi, math.pi, false, stroke);
    final carrotPath = Path()
      ..moveTo(bunCenter.dx - bunR * 0.1, bunCenter.dy + bunR * 0.65)
      ..lineTo(bunCenter.dx + bunR * 0.38, bunCenter.dy + bunR * 0.85)
      ..lineTo(bunCenter.dx + bunR * 0.05, bunCenter.dy + bunR * 1.35)
      ..close();
    canvas.drawPath(carrotPath, Paint()..color = const Color(0xFFFB923C));
    canvas.drawPath(carrotPath, stroke);

    // 5. 右侧角色：戴绿叶帽抱橡果的小仓鼠
    final hamCenter = Offset(w * 0.78, h * 0.58);
    final hamR = w * 0.105;
    final hamPaint = Paint()..color = const Color(0xFFE7C4A4);
    canvas.drawOval(Rect.fromCenter(center: Offset(hamCenter.dx, hamCenter.dy + hamR * 0.9), width: hamR * 1.45, height: hamR * 1.25), hamPaint);
    canvas.drawOval(Rect.fromCenter(center: hamCenter, width: hamR * 1.68, height: hamR * 1.45), hamPaint);
    canvas.drawOval(Rect.fromCenter(center: hamCenter, width: hamR * 1.68, height: hamR * 1.45), stroke);
    // 绿叶贝雷帽
    canvas.drawOval(
      Rect.fromCenter(center: Offset(hamCenter.dx, hamCenter.dy - hamR * 0.72), width: hamR * 1.05, height: hamR * 0.42),
      Paint()..color = const Color(0xFF4ADE80),
    );
    canvas.drawCircle(Offset(hamCenter.dx - hamR * 0.32, hamCenter.dy), hamR * 0.11, eyePaint);
    canvas.drawCircle(Offset(hamCenter.dx + hamR * 0.32, hamCenter.dy), hamR * 0.11, eyePaint);
    // 小橡果
    canvas.drawCircle(Offset(hamCenter.dx - hamR * 0.05, hamCenter.dy + hamR * 0.92), hamR * 0.26, Paint()..color = const Color(0xFFB45309));

    // 6. 草地小蘑菇与星芒点缀
    for (final mx in [0.14, 0.36, 0.65, 0.88]) {
      final mc = Offset(w * mx, h * 0.84);
      canvas.drawRect(Rect.fromCenter(center: Offset(mc.dx, mc.dy + 4), width: 5, height: 7), Paint()..color = Colors.white);
      canvas.drawArc(
        Rect.fromCenter(center: mc, width: 13, height: 11),
        math.pi,
        math.pi,
        true,
        Paint()..color = mx > 0.5 ? const Color(0xFFFCA5A5) : const Color(0xFF93C5FD),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CuteTrioPainter oldDelegate) => oldDelegate.compact != compact;
}

/// 1:1 复刻截图 3：《古装大女主 · 红金刺绣凤冠气场电影镜头》（支持动态光斑与呼吸运镜）
class _EmpressHeroineCinematicScene extends StatelessWidget {
  const _EmpressHeroineCinematicScene({this.progress = 0.0});
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0.15, -0.2),
          radius: 1.15,
          colors: [
            Color(0xFF7F1D1D),
            Color(0xFF450A0A),
            Color(0xFF140505),
          ],
        ),
      ),
      child: CustomPaint(
        painter: _EmpressHeroinePainter(progress: progress),
      ),
    );
  }
}

class _EmpressHeroinePainter extends CustomPainter {
  const _EmpressHeroinePainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. 宫廷朱红雕梁背景暖烛散景光晕
    final glow1 = Paint()..color = const Color(0xFFDC2626).withValues(alpha: 0.28);
    final glow2 = Paint()..color = const Color(0xFFF59E0B).withValues(alpha: 0.22);
    canvas.drawCircle(Offset(w * (0.78 - 0.08 * progress), h * 0.28), w * 0.34, glow1);
    canvas.drawCircle(Offset(w * (0.18 + 0.06 * progress), h * 0.22), w * 0.22, glow2);

    // 2. 红金重工刺绣华服肩领轮廓
    final robePath = Path()
      ..moveTo(w * 0.04, h)
      ..quadraticBezierTo(w * 0.16, h * 0.66, w * 0.44, h * 0.64)
      ..lineTo(w * 0.62, h * 0.66)
      ..quadraticBezierTo(w * 0.86, h * 0.72, w * 0.96, h)
      ..close();
    canvas.drawPath(
      robePath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF991B1B), Color(0xFF5C0B0B)],
        ).createShader(Rect.fromLTWH(0, h * 0.6, w, h * 0.4)),
    );

    // 金色云纹刺绣交领与胸前凤纹金饰
    final goldTrim = Paint()
      ..color = const Color(0xFFFBBF24)
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke;
    final collarPath = Path()
      ..moveTo(w * 0.34, h * 0.63)
      ..lineTo(w * 0.53, h * 0.84)
      ..lineTo(w * 0.66, h * 0.65);
    canvas.drawPath(collarPath, goldTrim);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.36, h * 0.83), width: w * 0.22, height: h * 0.11),
      Paint()..color = const Color(0xFFD97706),
    );

    // 3. 人物盘发、侧颜轮廓与凌厉眉眼朱唇
    final hairPaint = Paint()..color = const Color(0xFF0F0A0A);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.46, h * 0.34), width: w * 0.44, height: h * 0.38), hairPaint);
    canvas.drawCircle(Offset(w * 0.33, h * 0.20), w * 0.11, hairPaint);

    // 颈部与暖瓷侧颜
    final skinPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0xFFF5D0BA), Color(0xFFD49B7E)],
      ).createShader(Rect.fromLTWH(w * 0.3, h * 0.2, w * 0.4, h * 0.45));
    canvas.drawRect(Rect.fromCenter(center: Offset(w * 0.48, h * 0.60), width: w * 0.14, height: h * 0.14), skinPaint);
    final faceRect = Rect.fromCenter(center: Offset(w * 0.50, h * 0.40), width: w * 0.34, height: h * 0.34);
    canvas.drawOval(faceRect, skinPaint);

    // 鬓发掩映
    final templeHair = Path()
      ..moveTo(w * 0.32, h * 0.32)
      ..quadraticBezierTo(w * 0.44, h * 0.22, w * 0.64, h * 0.30)
      ..quadraticBezierTo(w * 0.50, h * 0.20, w * 0.33, h * 0.24)
      ..close();
    canvas.drawPath(templeHair, hairPaint);

    // 凤眼长眉与正红唇妆
    final browPaint = Paint()
      ..color = const Color(0xFF271714)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawArc(Rect.fromCenter(center: Offset(w * 0.50, h * 0.37), width: w * 0.12, height: h * 0.03), math.pi * 1.1, math.pi * 0.75, false, browPaint);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.50, h * 0.395), width: w * 0.06, height: h * 0.022), Paint()..color = const Color(0xFF1F1210));
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.55, h * 0.505), width: w * 0.065, height: h * 0.024),
      Paint()..color = const Color(0xFFB91C1C),
    );

    // 4. 金翠步摇凤钗与红宝石流苏（随视频播放微幅摇曳）
    final sway = math.sin(progress * math.pi * 4) * 3.5;
    final crownGold = Paint()..color = const Color(0xFFFBBF24);
    final jadePaint = Paint()..color = const Color(0xFF10B981);
    final tasselRed = Paint()
      ..color = const Color(0xFFEF4444)
      ..strokeWidth = 1.6;

    canvas.drawCircle(Offset(w * 0.36, h * 0.24), w * 0.045, crownGold);
    canvas.drawCircle(Offset(w * 0.40, h * 0.22), w * 0.024, jadePaint);
    for (int i = 0; i < 4; i++) {
      final tx = w * 0.33 + i * 5.0;
      canvas.drawLine(Offset(tx, h * 0.25), Offset(tx + sway, h * 0.39), tasselRed);
    }

    // 播放态金色火星流光粒子
    if (progress > 0) {
      final sparkPaint = Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.75);
      for (int i = 0; i < 6; i++) {
        final px = w * ((0.15 + i * 0.15 + progress * 0.25) % 1.0);
        final py = h * ((0.85 - progress * 0.6 - i * 0.11) % 1.0).abs();
        canvas.drawCircle(Offset(px, py), 2.2, sparkPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _EmpressHeroinePainter oldDelegate) => oldDelegate.progress != progress;
}

class _AtmosphericPortraitScene extends StatelessWidget {
  const _AtmosphericPortraitScene({
    required this.bgColors,
    required this.accentGlow,
    required this.coatColor,
    required this.sceneTag,
    required this.hasBridgeLights,
  });

  final List<Color> bgColors;
  final Color accentGlow;
  final Color coatColor;
  final String sceneTag;
  final bool hasBridgeLights;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: bgColors,
        ),
      ),
      child: Stack(
        children: [
          // 远岸古建灯火倒影
          if (hasBridgeLights)
            Positioned(
              left: 6,
              right: 6,
              top: 26,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(
                  6,
                  (i) => Container(
                    width: 12,
                    height: i.isEven ? 8 : 5,
                    decoration: BoxDecoration(
                      color: accentGlow.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(3),
                      boxShadow: [BoxShadow(color: accentGlow.withValues(alpha: 0.45), blurRadius: 8)],
                    ),
                  ),
                ),
              ),
            ),
          // 人物长发与高领毛呢剪影
          Align(
            alignment: Alignment.bottomCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF3D5C5),
                    borderRadius: BorderRadius.all(Radius.elliptical(36, 40)),
                  ),
                ),
                Transform.translate(
                  offset: const Offset(0, -4),
                  child: Container(
                    width: 66,
                    height: 54,
                    decoration: BoxDecoration(
                      color: coatColor,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PortraitVlogVideoScene extends StatelessWidget {
  const _PortraitVlogVideoScene({
    required this.bgColors,
    required this.skinTone,
    required this.hairColor,
    this.hasBeret = false,
    this.progress = 0.0,
  });

  final List<Color> bgColors;
  final Color skinTone;
  final Color hairColor;
  final bool hasBeret;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: bgColors,
        ),
      ),
      child: Center(
        child: Transform.translate(
          offset: Offset(math.sin(progress * math.pi * 2) * 3, 6),
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 78,
                height: 88,
                decoration: BoxDecoration(
                  color: hairColor,
                  borderRadius: BorderRadius.circular(38),
                ),
              ),
              Container(
                width: 58,
                height: 66,
                decoration: BoxDecoration(
                  color: skinTone,
                  borderRadius: const BorderRadius.all(Radius.elliptical(58, 66)),
                ),
              ),
              if (hasBeret)
                Positioned(
                  top: -8,
                  child: Container(
                    width: 72,
                    height: 26,
                    decoration: BoxDecoration(
                      color: const Color(0xFF3F3F46),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FestiveFamilyScene extends StatelessWidget {
  const _FestiveFamilyScene({this.progress = 0.0});
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFB91C1C), Color(0xFF7F1D1D), Color(0xFF1E293B)],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 8,
            right: 12,
            child: Container(
              width: 22,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444),
                border: Border.all(color: const Color(0xFFFBBF24), width: 1.5),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEBC3AB),
                    shape: BoxShape.circle,
                  ),
                ),
                Container(
                  width: 72,
                  height: 42,
                  decoration: const BoxDecoration(
                    color: Color(0xFF1E3A8A),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CyberSunsetScene extends StatelessWidget {
  const _CyberSunsetScene({required this.isCyber, this.progress = 0.0});
  final bool isCyber;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isCyber
              ? const [Color(0xFF0F172A), Color(0xFF4C1D95), Color(0xFF06B6D4)]
              : const [Color(0xFFFB7185), Color(0xFFFBBF24), Color(0xFF38BDF8)],
        ),
      ),
      child: Center(
        child: Transform.scale(
          scale: 1.0 + 0.06 * math.sin(progress * math.pi * 2),
          child: Text(
            isCyber ? '🌆' : '🌅',
            style: const TextStyle(fontSize: 44),
          ),
        ),
      ),
    );
  }
}

/// 全屏沉浸式图片检视 / 视频动态播放器弹窗
void showGeneratedMediaLightbox(BuildContext context, GeneratedMediaItem item) {
  final state = SamesoulScope.of(context);
  showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.86),
    builder: (ctx) => _LightboxDialogBody(item: item, state: state),
  );
}

class _LightboxDialogBody extends StatefulWidget {
  const _LightboxDialogBody({required this.item, required this.state});
  final GeneratedMediaItem item;
  final SamesoulAppState state;

  @override
  State<_LightboxDialogBody> createState() => _LightboxDialogBodyState();
}

class _LightboxDialogBodyState extends State<_LightboxDialogBody> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(seconds: widget.item.durationSeconds.clamp(4, 15)),
    );
    if (widget.item.isVideo) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF14171F),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SamesoulBadge.blue(item.isVideo ? '🎬 AI 视频预览 · 播放中' : '🎨 AI 图像高清预览'),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(color: Colors.white12, shape: BoxShape.circle),
                      child: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: AspectRatio(
                  aspectRatio: item.isVideo
                      ? ((item.ratio == '16:9' || item.ratio == '21:9') ? 16 / 9 : 0.92)
                      : 1.38,
                  child: item.hasPlayableVideoUrl
                      ? buildPlatformVideoPlayer(
                          videoUrl: item.networkUrl!,
                          posterUrl: item.lastFrameUrl,
                          autoPlay: true,
                          showControls: true,
                          borderRadius: 18,
                        )
                      : AnimatedBuilder(
                          animation: _ctrl,
                          builder: (context, _) => MediaPresetCanvas(
                            item: item,
                            animProgress: item.isVideo ? _ctrl.value : 0.0,
                          ),
                        ),
                ),
              ),
              if (item.isVideo && !item.hasPlayableVideoUrl) ...[
                const SizedBox(height: 10),
                AnimatedBuilder(
                  animation: _ctrl,
                  builder: (context, _) => Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          if (_ctrl.isAnimating) {
                            _ctrl.stop();
                          } else {
                            _ctrl.repeat();
                          }
                          setState(() {});
                        },
                        child: Icon(
                          _ctrl.isAnimating ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: _ctrl.value,
                            minHeight: 4,
                            backgroundColor: Colors.white24,
                            valueColor: const AlwaysStoppedAnimation(Color(0xFF3B82F6)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '00:${item.durationSeconds.toString().padLeft(2, '0')}',
                        style: const TextStyle(fontSize: 12, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                item.title,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
              ),
              const SizedBox(height: 4),
              Text(
                '生成提示词：${item.prompt}',
                style: const TextStyle(fontSize: 12.5, color: Colors.white70, height: 1.45),
              ),
              const SizedBox(height: 4),
              Text(
                '归档状态：${item.createdTime} · 已自动存入「资料库 → 影音内容」',
                style: const TextStyle(fontSize: 11.5, color: Colors.white54),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SamesoulButton(
                    label: item.isVideo ? '💬 编辑/续拍视频' : '💬 引用微调画面',
                    primary: true,
                    onTap: () {
                      Navigator.pop(context);
                      widget.state.prepareQuoteChatDraft(
                        emoji: item.isVideo ? '🎬' : '🎨',
                        displayTitle: item.title,
                        fullContext: item.prompt,
                        draftPrompt: item.isVideo ? '把刚才的视频往后延长 5 秒' : '帮我换个小动物或者调整一下配色',
                      );
                    },
                  ),
                  if (item.isDraft && item.status == 'succeeded')
                    SamesoulButton(
                      label: '✨ 转720p正式片',
                      onTap: () {
                        Navigator.pop(context);
                        widget.state.promoteDraftVideoItem(item);
                        showSamesoulToast(context, '已提交 720p 正式高清视频任务');
                      },
                    ),
                  if (item.hasPlayableVideoUrl)
                    SamesoulButton(
                      label: '下载原片 ↗',
                      onTap: () => openExternalMediaUrl(item.networkUrl!),
                    ),
                  SamesoulButton(
                    label: '打开资源库',
                    onTap: () {
                      final nav = Navigator.of(context);
                      nav.pop();
                      nav.push(
                        MaterialPageRoute(builder: (_) => const MuseResourceLibraryScreen(initialTab: 1)),
                      );
                    },
                  ),
                  SamesoulButton(
                    label: '删除',
                    onTap: () {
                      Navigator.pop(context);
                      widget.state.deleteGeneratedMedia(item.id);
                      showSamesoulToast(context, '已从影音内容中删除');
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
