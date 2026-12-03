import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../agent/agent_runtime.dart';

class ChatQuoteAttachment {
  const ChatQuoteAttachment({
    required this.displayTitle,
    required this.fullContext,
    this.emoji,
  });
  final String? emoji;
  final String displayTitle;
  final String fullContext;
}

class ForYouFeedItem {
  ForYouFeedItem({
    required this.id,
    required this.iconType,
    required this.emoji,
    required this.title,
    required this.timeAgo,
    required this.body,
    required this.ctaLabel,
    required this.ctaDraftPrompt,
    this.inlineTags = const [],
    this.illustrationPose,
    this.feedbackState,
  });

  final String id;
  final String iconType;
  final String emoji;
  final String title;
  final String timeAgo;
  final String body;
  final List<String> inlineTags;
  final String? illustrationPose;
  final String ctaLabel;
  final String ctaDraftPrompt;
  String? feedbackState;
}

class GeneratedMediaItem {
  const GeneratedMediaItem({
    required this.id,
    required this.isVideo,
    required this.title,
    required this.prompt,
    required this.artPreset,
    required this.createdTime,
    this.durationSeconds = 6,
    this.networkUrl,
    this.lastFrameUrl,
    this.taskId,
    this.arkTaskId,
    this.status = 'succeeded',
    this.isDraft = false,
    this.hasAudio = true,
    this.ratio,
    this.resolution,
    this.errorMessage,
    this.memoryBytes,
  });

  final String id;
  final bool isVideo;
  final String title;
  final String prompt;
  final String artPreset;
  final String createdTime;
  final int durationSeconds;
  final String? networkUrl;
  final String? lastFrameUrl;
  final String? taskId;
  final String? arkTaskId;
  final String status; // queued | running | succeeded | failed | expired
  final bool isDraft;
  final bool hasAudio;
  final String? ratio;
  final String? resolution;
  final String? errorMessage;
  final Uint8List? memoryBytes;

  bool get isPendingTask => status == 'queued' || status == 'running';
  bool get hasPlayableVideoUrl => isVideo && networkUrl != null && networkUrl!.trim().isNotEmpty;

  GeneratedMediaItem copyWith({
    String? createdTime,
    int? durationSeconds,
    String? networkUrl,
    String? lastFrameUrl,
    String? taskId,
    String? arkTaskId,
    String? status,
    bool? isDraft,
    bool? hasAudio,
    String? ratio,
    String? resolution,
    String? errorMessage,
  }) {
    return GeneratedMediaItem(
      id: id,
      isVideo: isVideo,
      title: title,
      prompt: prompt,
      artPreset: artPreset,
      createdTime: createdTime ?? this.createdTime,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      networkUrl: networkUrl ?? this.networkUrl,
      lastFrameUrl: lastFrameUrl ?? this.lastFrameUrl,
      taskId: taskId ?? this.taskId,
      arkTaskId: arkTaskId ?? this.arkTaskId,
      status: status ?? this.status,
      isDraft: isDraft ?? this.isDraft,
      hasAudio: hasAudio ?? this.hasAudio,
      ratio: ratio ?? this.ratio,
      resolution: resolution ?? this.resolution,
      errorMessage: errorMessage ?? this.errorMessage,
      memoryBytes: memoryBytes,
    );
  }
}

class ChatFileCardAttachment {
  const ChatFileCardAttachment({
    required this.fileName,
    required this.sizeLabel,
    required this.extension,
    this.contentPreview,
    this.linkedMedia,
    this.linkedDocId,
  });

  final String fileName;
  final String sizeLabel;
  final String extension;
  final String? contentPreview;
  final GeneratedMediaItem? linkedMedia;
  final String? linkedDocId;

  ChatFileCardAttachment copyWith({GeneratedMediaItem? linkedMedia, String? sizeLabel}) {
    return ChatFileCardAttachment(
      fileName: fileName,
      sizeLabel: sizeLabel ?? this.sizeLabel,
      extension: extension,
      contentPreview: contentPreview,
      linkedMedia: linkedMedia ?? this.linkedMedia,
      linkedDocId: linkedDocId,
    );
  }
}

class ChatMessage {
  ChatMessage({
    required this.isUser,
    required this.text,
    this.tag,
    this.actionLabel,
    this.actionRoute,
    this.richWidgetType,
    this.isProactivePush = false,
    this.feedbackState,
    this.timeSeparator,
    this.agentTrace,
    this.isPendingThinking = false,
    this.quotedText,
    this.quotedEmoji,
    this.reactionEmoji,
    this.standaloneMedia,
    this.fileAttachment,
    this.sourceBadges = const [],
  });

  final bool isUser;
  String text;
  String? tag;
  String? actionLabel;
  String? actionRoute;
  String? richWidgetType;
  final bool isProactivePush;
  String? feedbackState;
  final String? timeSeparator;
  AgentTurnTrace? agentTrace;
  bool isPendingThinking;
  final String? quotedText;
  final String? quotedEmoji;
  String? reactionEmoji;
  GeneratedMediaItem? standaloneMedia;
  ChatFileCardAttachment? fileAttachment;
  List<String> sourceBadges;
}

class MuseFeedChartBar {
  const MuseFeedChartBar({
    required this.label,
    required this.ratio,
    required this.valueText,
    this.isHighlightBlack = true,
  });

  final String label;
  final double ratio;
  final String valueText;
  final bool isHighlightBlack;
}

class MuseFeedPost {
  MuseFeedPost({
    required this.id,
    required this.iconEmoji,
    required this.iconBg,
    required this.title,
    this.leadText = '',
    this.linkText,
    required this.tailText,
    required this.timeLabel,
    required this.sourceInfo,
    this.photoBannerTitle,
    this.photoBannerSubtitle,
    this.secondPhotoTitle,
    this.photoColors,
    this.chartTitle,
    this.chartBars,
    this.isProactiveAction = false,
    this.actionPrompt,
    this.liked = false,
    this.disliked = false,
  });

  final String id;
  final String iconEmoji;
  final Color iconBg;
  final String title;
  final String leadText;
  final String? linkText;
  final String tailText;
  final String timeLabel;
  final String sourceInfo;
  final String? photoBannerTitle;
  final String? photoBannerSubtitle;
  final String? secondPhotoTitle;
  final List<Color>? photoColors;
  final String? chartTitle;
  final List<MuseFeedChartBar>? chartBars;
  final bool isProactiveAction;
  final String? actionPrompt;
  bool liked;
  bool disliked;
}
