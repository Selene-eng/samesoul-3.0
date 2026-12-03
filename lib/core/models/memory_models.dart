class PersonWiki {
  PersonWiki({
    required this.id,
    required this.name,
    required this.role,
    required this.summary,
    required this.promises,
    required this.timeline,
  });
  final String id;
  String name;
  String role;
  String summary;
  final List<String> promises;
  final List<String> timeline;
}

class MatterWiki {
  MatterWiki({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.tense,
    required this.source,
  });
  final String id;
  String title;
  String subtitle;
  String tense;
  final String source;
}

class RecordingSession {
  RecordingSession({
    required this.id,
    required this.meta,
    required this.title,
    required this.summary,
    required this.otherSpeaker,
    required this.otherRaw,
    required this.otherGist,
    required this.myRaw,
    required this.extractedTodos,
  });
  final String id;
  final String meta;
  final String title;
  final String summary;
  String otherSpeaker;
  final String otherRaw;
  final String otherGist;
  final String myRaw;
  final List<(String title, String sub, bool synced)> extractedTodos;
}

class DocItem {
  DocItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.isAiGenerated,
    required this.content,
    this.originChatHint,
  });
  final String id;
  String title;
  final String subtitle;
  final bool isAiGenerated;
  String content;
  final String? originChatHint;
}

class MemoryNoteCard {
  MemoryNoteCard({
    required this.id,
    required this.title,
    required this.updatedLabel,
    required this.createdOrder,
    required this.updatedOrder,
    required this.content,
    this.originHint,
  });
  final String id;
  String title;
  String updatedLabel;
  final int createdOrder;
  int updatedOrder;
  String content;
  final String? originHint;
}

class MemoryFolder {
  MemoryFolder({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.notes,
  });
  final String id;
  String name;
  final String subtitle;
  final List<MemoryNoteCard> notes;
}
