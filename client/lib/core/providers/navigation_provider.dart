import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chat_models.dart';
import 'samesoul_providers.dart';

class NavigationSlice {
  const NavigationSlice({
    required this.activeTab,
    required this.todayPrimaryView,
    required this.workSubTab,
    required this.memorySubTab,
    required this.libraryContentTab,
    required this.pendingChatQuote,
    required this.pendingInputDraft,
    required this.inputDraftRevision,
  });

  final int activeTab;
  final int todayPrimaryView;
  final int workSubTab;
  final int memorySubTab;
  final int libraryContentTab;
  final ChatQuoteAttachment? pendingChatQuote;
  final String? pendingInputDraft;
  final int inputDraftRevision;
}

class NavigationController extends Notifier<NavigationSlice> {
  @override
  NavigationSlice build() {
    final root = ref.watch(samesoulRootStateProvider);
    return NavigationSlice(
      activeTab: root.activeTab,
      todayPrimaryView: root.todayPrimaryView,
      workSubTab: root.workSubTab,
      memorySubTab: root.memorySubTab,
      libraryContentTab: root.libraryContentTab,
      pendingChatQuote: root.pendingChatQuote,
      pendingInputDraft: root.pendingInputDraft,
      inputDraftRevision: root.inputDraftRevision,
    );
  }

  void setTab(int index) => ref.read(samesoulRootStateProvider).setTab(index);
  void setTodayPrimaryView(int v) => ref.read(samesoulRootStateProvider).setTodayPrimaryView(v);
  void setMemorySubTab(int v) => ref.read(samesoulRootStateProvider).setMemorySubTab(v);
  void setLibraryContentTab(int v) => ref.read(samesoulRootStateProvider).setLibraryContentTab(v);
  void openMediaGalleryTab() => ref.read(samesoulRootStateProvider).openMediaGalleryTab();
  void clearPendingChatQuote() => ref.read(samesoulRootStateProvider).clearPendingChatQuote();
}

final navigationProvider = NotifierProvider<NavigationController, NavigationSlice>(
  NavigationController.new,
);
