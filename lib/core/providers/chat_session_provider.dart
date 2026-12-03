import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chat_models.dart';
import 'samesoul_providers.dart';

class ChatSessionSlice {
  const ChatSessionSlice({
    required this.chatMessages,
    required this.sideChatMessages,
    required this.quickAlertMessages,
    required this.forYouFeedItems,
    required this.hasUnreadQuickAlert,
    required this.isStreamingTurn,
  });

  final List<ChatMessage> chatMessages;
  final List<ChatMessage> sideChatMessages;
  final List<ChatMessage> quickAlertMessages;
  final List<ForYouFeedItem> forYouFeedItems;
  final bool hasUnreadQuickAlert;
  final bool isStreamingTurn;
}

class ChatSessionController extends Notifier<ChatSessionSlice> {
  @override
  ChatSessionSlice build() {
    final root = ref.watch(samesoulRootStateProvider);
    return ChatSessionSlice(
      chatMessages: root.chatMessages,
      sideChatMessages: root.sideChatMessages,
      quickAlertMessages: root.quickAlertMessages,
      forYouFeedItems: root.forYouFeedItems,
      hasUnreadQuickAlert: root.hasUnreadQuickAlert,
      isStreamingTurn: root.isStreamingTurn,
    );
  }

  Future<void> sendChatMessage(String text) =>
      ref.read(samesoulRootStateProvider).sendChatMessage(text);

  Future<void> sendSideChatMessage(String text) =>
      ref.read(samesoulRootStateProvider).sendSideChatMessage(text);

  void setProactivePushFeedback(ChatMessage msg, bool isUseful) =>
      ref.read(samesoulRootStateProvider).setProactivePushFeedback(msg, isUseful);

  void setForYouItemFeedback(String itemId, bool isLike) =>
      ref.read(samesoulRootStateProvider).setForYouItemFeedback(itemId, isLike);
}

final chatSessionProvider = NotifierProvider<ChatSessionController, ChatSessionSlice>(
  ChatSessionController.new,
);
