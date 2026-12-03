import 'package:flutter/material.dart';

class ApprovalItem {
  ApprovalItem({
    required this.id,
    required this.title,
    required this.source,
    required this.gateTag,
    this.draftPreview,
    this.resolved = false,
    this.resolutionText,
  });
  final String id;
  final String title;
  final String source;
  final String gateTag;
  final String? draftPreview;
  bool resolved;
  String? resolutionText;
}

class PromiseItem {
  PromiseItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.isMine,
    this.draftText,
    this.done = false,
  });
  final String id;
  final String title;
  final String subtitle;
  final bool isMine;
  final String? draftText;
  bool done;
}

class TaskTemplateItem {
  const TaskTemplateItem({
    required this.id,
    required this.category,
    required this.icon,
    required this.title,
    required this.description,
    this.isCronRecommend = false,
  });
  final String id;
  final String category;
  final IconData icon;
  final String title;
  final String description;
  final bool isCronRecommend;
}

class CloudSandboxTask {
  CloudSandboxTask({
    required this.id,
    required this.title,
    required this.statusBadge,
    required this.runtimeMeta,
    required this.steps,
    this.isMiniTool = false,
    this.active = true,
  });
  final String id;
  final String title;
  final String statusBadge;
  final String runtimeMeta;
  final List<(String title, String sub, bool done)> steps;
  final bool isMiniTool;
  bool active;
}

class SpaceItem {
  SpaceItem({
    required this.id,
    required this.emoji,
    required this.name,
    required this.goalTitle,
    required this.progress,
    required this.progressMeta,
    required this.experts,
    required this.pendingAction,
    required this.contactName,
    required this.contactNote,
    required this.docs,
  });
  final String id;
  final String emoji;
  final String name;
  final String goalTitle;
  final double progress;
  final String progressMeta;
  List<String> experts;
  final String pendingAction;
  final String contactName;
  final String contactNote;
  final List<String> docs;
}

class MuseTrackedGoalItem {
  MuseTrackedGoalItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    this.completed = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final String category;
  bool completed;
}
