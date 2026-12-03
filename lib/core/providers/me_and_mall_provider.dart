import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/me_models.dart';
import 'samesoul_providers.dart';

class MeAndMallSlice {
  const MeAndMallSlice({
    required this.agentName,
    required this.vipTier,
    required this.thinkingMode,
    required this.intimacyScore,
    required this.deviceNodes,
    required this.appConnectors,
    required this.experts,
    required this.skillsMarket,
    required this.rules,
    required this.familyMembers,
    required this.mallProducts,
    required this.mallCart,
    required this.mallOrders,
    required this.chatBubbleThemeIndex,
  });

  final String agentName;
  final String vipTier;
  final String thinkingMode;
  final int intimacyScore;
  final List<DeviceNodeItem> deviceNodes;
  final List<AppConnectorEntry> appConnectors;
  final List<ExpertItem> experts;
  final List<SkillMarketItem> skillsMarket;
  final List<RuleItem> rules;
  final List<FamilyMemberItem> familyMembers;
  final List<MallProductItem> mallProducts;
  final Map<String, int> mallCart;
  final List<MallOrderItem> mallOrders;
  final int chatBubbleThemeIndex;
}

class MeAndMallController extends Notifier<MeAndMallSlice> {
  @override
  MeAndMallSlice build() {
    final root = ref.watch(samesoulRootStateProvider);
    return MeAndMallSlice(
      agentName: root.agentName,
      vipTier: root.vipTier,
      thinkingMode: root.thinkingMode,
      intimacyScore: root.intimacyScore,
      deviceNodes: root.deviceNodes,
      appConnectors: root.appConnectors,
      experts: root.experts,
      skillsMarket: root.skillsMarket,
      rules: root.rules,
      familyMembers: root.familyMembers,
      mallProducts: root.mallProducts,
      mallCart: root.mallCart,
      mallOrders: root.mallOrders,
      chatBubbleThemeIndex: root.chatBubbleThemeIndex,
    );
  }

  void setAgentName(String name) => ref.read(samesoulRootStateProvider).setAgentName(name);
  void setThinkingMode(String mode) => ref.read(samesoulRootStateProvider).setThinkingMode(mode);
  void addToMallCart(String id) => ref.read(samesoulRootStateProvider).addToMallCart(id);
  void claimSimulateInviteBonus() => ref.read(samesoulRootStateProvider).claimSimulateInviteBonus();
}

final meAndMallProvider = NotifierProvider<MeAndMallController, MeAndMallSlice>(
  MeAndMallController.new,
);
