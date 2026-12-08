import 'package:flutter/material.dart';

class ExpertItem {
  ExpertItem({
    required this.id,
    required this.name,
    required this.desc,
    required this.scope,
    required this.category,
    required this.tags,
    required this.heatText,
    required this.heatScore,
    required this.createdOrder,
    required this.avatarBg,
    required this.avatarEmoji,
    required this.enabled,
    this.isTeam = false,
    this.isCreatedByMe = false,
    this.isPublished = false,
    this.spaceName,
  });
  final String id;
  String name;
  String desc;
  String scope;
  String category;
  List<String> tags;
  String heatText;
  final double heatScore;
  final int createdOrder;
  final Color avatarBg;
  final String avatarEmoji;
  bool enabled;
  final bool isTeam;
  final bool isCreatedByMe;
  bool isPublished;
  String? spaceName;
}

class ExpertTopicBanner {
  const ExpertTopicBanner({
    required this.title,
    required this.categoryTarget,
    required this.topGradient,
    required this.emoji,
    required this.subItems,
  });
  final String title;
  final String categoryTarget;
  final List<Color> topGradient;
  final String emoji;
  final List<String> subItems;
}

class IntimacyQuest {
  IntimacyQuest({
    required this.id,
    required this.title,
    required this.subtitle,
    this.capNote,
    required this.points,
    this.completed = false,
    this.actionRoute,
  });
  final String id;
  final String title;
  final String subtitle;
  final String? capNote;
  final int points;
  bool completed;
  final String? actionRoute;
}

class DeviceNodeItem {
  DeviceNodeItem({
    required this.id,
    required this.deviceType,
    required this.title,
    required this.connectTitle,
    required this.statusText,
    required this.capabilities,
    this.connected = false,
    this.isPrimaryAlwaysOn = false,
  });
  final String id;
  final String deviceType;
  final String title;
  final String connectTitle;
  String statusText;
  final String capabilities;
  bool connected;
  final bool isPrimaryAlwaysOn;
}

class AppConnectorEntry {
  AppConnectorEntry({
    required this.id,
    required this.tier,
    required this.name,
    required this.subtitle,
    required this.icon,
    required this.iconBg,
    this.brandKey,
    this.connected = false,
    this.requiresParentFirst = false,
    this.requiredDeviceId,
    this.statusMessage,
  });
  final String id;
  final String tier;
  final String name;
  final String subtitle;
  final IconData icon;
  final Color iconBg;
  final String? brandKey;
  bool connected;
  final bool requiresParentFirst;
  final String? requiredDeviceId;
  String? statusMessage;
}

class SkillMarketItem {
  SkillMarketItem({
    required this.id,
    required this.slug,
    required this.title,
    required this.triggerDesc,
    required this.scopeLock,
    required this.icon,
    required this.iconColor,
    this.isOfficial = true,
    this.authorized = true,
    this.originLabel = '自定义',
  });
  final String id;
  final String slug;
  final String title;
  final String triggerDesc;
  final String scopeLock;
  final IconData icon;
  final Color iconColor;
  final bool isOfficial;
  final String originLabel;
  bool authorized;
}

class RuleItem {
  RuleItem({
    required this.title,
    required this.source,
    required this.category,
    this.enabled = true,
  });
  final String title;
  final String source;
  String category;
  bool enabled;
}

class FamilyMemberItem {
  FamilyMemberItem({
    required this.id,
    required this.name,
    required this.relation,
    required this.avatarEmoji,
    required this.avatarBg,
    required this.statusSummary,
    required this.dietAndCareNote,
    this.voiceprintBound = true,
    this.allowRelayMessage = true,
    this.shareHealthAlerts = true,
    this.shareFamilyCalendar = true,
  });

  final String id;
  final String name;
  final String relation;
  final String avatarEmoji;
  final Color avatarBg;
  String statusSummary;
  String dietAndCareNote;
  bool voiceprintBound;
  bool allowRelayMessage;
  bool shareHealthAlerts;
  bool shareFamilyCalendar;
}

class FamilySharedReminder {
  FamilySharedReminder({
    required this.id,
    required this.title,
    required this.targetLabel,
    required this.timeTag,
    required this.sourceHint,
    this.done = false,
  });

  final String id;
  final String title;
  final String targetLabel;
  final String timeTag;
  final String sourceHint;
  bool done;
}

class MallProductItem {
  const MallProductItem({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.category,
    required this.badge,
    required this.emoji,
    required this.gradientColors,
    required this.price,
    required this.originalPrice,
    required this.highlights,
    required this.aiLinkageDesc,
    this.bindDeviceType = 'wearable',
  });

  final String id;
  final String name;
  final String subtitle;
  final String category;
  final String badge;
  final String emoji;
  final List<Color> gradientColors;
  final int price;
  final int originalPrice;
  final List<String> highlights;
  final String aiLinkageDesc;
  final String bindDeviceType;
}

class MallOrderItem {
  MallOrderItem({
    required this.id,
    required this.title,
    required this.statusText,
    required this.pricePaid,
    required this.createdTime,
    required this.emoji,
    this.deviceActivated = false,
  });

  final String id;
  final String title;
  String statusText;
  final int pricePaid;
  final String createdTime;
  final String emoji;
  bool deviceActivated;
}
