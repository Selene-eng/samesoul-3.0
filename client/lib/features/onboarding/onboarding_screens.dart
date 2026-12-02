import 'package:flutter/material.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/samesoul_theme.dart';
import '../../shared/widgets/samesoul_widgets.dart';

class OnboardingFlowScreen extends StatefulWidget {
  const OnboardingFlowScreen({super.key});

  @override
  State<OnboardingFlowScreen> createState() => _OnboardingFlowScreenState();
}

class _OnboardingFlowScreenState extends State<OnboardingFlowScreen> {
  int _step = 0;
  String? _q1Answer;
  String? _q2Answer;

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    return SamesoulGradientScaffold(
      maxWidth: 600,
      body: SafeArea(
        child: _step == 0 ? _buildStep1(context, state) : _buildStep2(context, state),
      ),
    );
  }

  Widget _buildStep1(BuildContext context, SamesoulAppState state) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(SamesoulSpacing.page),
            children: [
              const Row(
                children: [
                  SamesoulMascotAvatar(size: 36),
                  SizedBox(width: 10),
                  Text('先让我认识你 (1/2)', style: SamesoulText.heroTitle),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                '不用改变原有的手机习惯——微信合并转发、轻敲背面截屏、捏一下耳机都能找我。连接越多，亲密度与默契越高。',
                style: SamesoulText.description,
              ),
              const SizedBox(height: 18),
              const SamesoulSectionLabel('移动端个人高频入口（强烈推荐）'),
              SamesoulGroupedList(
                children: [
                  SamesoulRow(
                    title: '微信「转发即记」服务号',
                    subtitle: '群聊交代、长语音、发票转发秒提承诺与草稿 (+20分)',
                    trailing: SamesoulSwitch(
                      value: state.onboardSwitches['wechat_forward'] ?? true,
                      onChanged: (_) => state.toggleOnboardSwitch('wechat_forward'),
                    ),
                  ),
                  SamesoulRow(
                    title: '轻敲背面截屏与系统分享',
                    subtitle: '小红书餐厅收藏、机票截图自动核对日程与忌口',
                    trailing: SamesoulSwitch(
                      value: state.onboardSwitches['share_screenshot'] ?? true,
                      onChanged: (_) => state.toggleOnboardSwitch('share_screenshot'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const SamesoulSectionLabel('本机数据与穿戴硬件（只读感知 · 写入必经门禁）'),
              SamesoulGroupedList(
                children: [
                  SamesoulRow(
                    title: '系统日历与健康趋势',
                    subtitle: '读取日程冲突与睡眠/HRV 波动',
                    trailing: SamesoulSwitch(
                      value: state.onboardSwitches['calendar'] ?? true,
                      onChanged: (_) => state.toggleOnboardSwitch('calendar'),
                    ),
                  ),
                  SamesoulRow(
                    title: '蓝牙耳机 & 智能手表',
                    subtitle: '不掏手机录闪念，重要会议耳边悄悄播报',
                    trailing: SamesoulSwitch(
                      value: state.onboardSwitches['earbuds'] ?? true,
                      onChanged: (_) => state.toggleOnboardSwitch('earbuds'),
                    ),
                  ),
                  SamesoulRow(
                    title: 'AI 眼镜（线下 15 秒声纹只记我说的）',
                    subtitle: '本人原话提炼承诺，他人仅留脱敏摘要',
                    trailing: SamesoulSwitch(
                      value: state.onboardSwitches['glasses'] ?? false,
                      onChanged: (_) => state.toggleOnboardSwitch('glasses'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
          child: Row(
            children: [
              Expanded(
                child: SamesoulButton(
                  label: '先跳过',
                  onTap: () => state.setShowOnboarding(false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: SamesoulButton(
                  label: '继续 →',
                  primary: true,
                  onTap: () => setState(() => _step = 1),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep2(BuildContext context, SamesoulAppState state) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(SamesoulSpacing.page),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () => setState(() => _step = 0),
                    child: const Text('← 返回', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                  const SamesoulBadge.blue('2 / 2'),
                ],
              ),
              const SizedBox(height: 12),
              const Text('这是我眼里的你', style: SamesoulText.heroTitle),
              const SizedBox(height: 6),
              const Text('不确定的我会先问再记，绝不拿着旧猜测好心办坏事。', style: SamesoulText.description),
              const SizedBox(height: 16),
              SamesoulCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('日历里几乎没会议，平时工作安排主要在微信里吗？', style: SamesoulText.rowTitle),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: SamesoulButton(
                            label: _q1Answer == '是的' ? '✓ 是的，多在微信' : '是的',
                            primary: _q1Answer == '是的',
                            onTap: () => setState(() => _q1Answer = '是的'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SamesoulButton(
                            label: _q1Answer == '不是' ? '✓ 不是' : '不是',
                            primary: _q1Answer == '不是',
                            onTap: () => setState(() => _q1Answer = '不是'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SamesoulCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('近一周平均睡 5 小时 50 分，是近期阶段性忙还是习惯？', style: SamesoulText.rowTitle),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: SamesoulButton(
                            label: _q2Answer == '最近' ? '✓ 近期阶段性忙' : '最近才这样',
                            primary: _q2Answer == '最近',
                            onTap: () => setState(() => _q2Answer = '最近'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SamesoulButton(
                            label: _q2Answer == '一直' ? '✓ 一直如此' : '一直如此',
                            primary: _q2Answer == '一直',
                            onTap: () => setState(() => _q2Answer = '一直'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
          child: SizedBox(
            width: double.infinity,
            child: SamesoulButton(
              label: '进入 Samesoul 3.0',
              primary: true,
              onTap: () => state.setShowOnboarding(false),
            ),
          ),
        ),
      ],
    );
  }
}
