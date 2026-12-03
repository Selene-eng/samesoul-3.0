import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chat_models.dart';
import '../models/memory_models.dart';
import 'samesoul_providers.dart';

class MemoryAndMediaSlice {
  const MemoryAndMediaSlice({
    required this.userPreferredTitle,
    required this.wikiAbout,
    required this.memoryFolders,
    required this.docs,
    required this.generatedMediaItems,
    required this.peopleWiki,
    required this.mattersWiki,
    required this.recordings,
  });

  final String userPreferredTitle;
  final String wikiAbout;
  final List<MemoryFolder> memoryFolders;
  final List<DocItem> docs;
  final List<GeneratedMediaItem> generatedMediaItems;
  final List<PersonWiki> peopleWiki;
  final List<MatterWiki> mattersWiki;
  final List<RecordingSession> recordings;
}

class MemoryAndMediaController extends Notifier<MemoryAndMediaSlice> {
  @override
  MemoryAndMediaSlice build() {
    final root = ref.watch(samesoulRootStateProvider);
    return MemoryAndMediaSlice(
      userPreferredTitle: root.userPreferredTitle,
      wikiAbout: root.wikiAbout,
      memoryFolders: root.memoryFolders,
      docs: root.docs,
      generatedMediaItems: root.generatedMediaItems,
      peopleWiki: root.peopleWiki,
      mattersWiki: root.mattersWiki,
      recordings: root.recordings,
    );
  }

  void updateWikiAbout(String about, String portrait) =>
      ref.read(samesoulRootStateProvider).updateWikiAbout(about, portrait);

  void addNoteToFolder(String folderId, String title, String content) =>
      ref.read(samesoulRootStateProvider).addNoteToFolder(folderId, title, content);

  void addUploadedDoc(String title, String content) =>
      ref.read(samesoulRootStateProvider).addUploadedDoc(title, content);
}

final memoryAndMediaProvider = NotifierProvider<MemoryAndMediaController, MemoryAndMediaSlice>(
  MemoryAndMediaController.new,
);
