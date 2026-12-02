import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'samesoul_providers.dart';

class BackendGatewaySlice {
  const BackendGatewaySlice({
    required this.backendBaseUrl,
    required this.backendEnabled,
    required this.backendConnected,
    required this.sseStreamingEnabled,
    required this.backendStatusLabel,
    required this.lastCheckpointId,
    required this.checkpointerBackend,
    required this.checkpointHistory,
    required this.llmProviderPreset,
    required this.llmBaseUrl,
    required this.llmModelName,
    required this.llmApiKey,
  });

  final String backendBaseUrl;
  final bool backendEnabled;
  final bool backendConnected;
  final bool sseStreamingEnabled;
  final String backendStatusLabel;
  final String? lastCheckpointId;
  final String? checkpointerBackend;
  final List<Map<String, dynamic>> checkpointHistory;
  final String llmProviderPreset;
  final String llmBaseUrl;
  final String llmModelName;
  final String llmApiKey;
}

class BackendGatewayController extends Notifier<BackendGatewaySlice> {
  @override
  BackendGatewaySlice build() {
    final root = ref.watch(samesoulRootStateProvider);
    return BackendGatewaySlice(
      backendBaseUrl: root.backendBaseUrl,
      backendEnabled: root.backendEnabled,
      backendConnected: root.backendConnected,
      sseStreamingEnabled: root.sseStreamingEnabled,
      backendStatusLabel: root.backendStatusLabel,
      lastCheckpointId: root.lastCheckpointId,
      checkpointerBackend: root.checkpointerBackend,
      checkpointHistory: List.unmodifiable(root.checkpointHistory),
      llmProviderPreset: root.llmProviderPreset,
      llmBaseUrl: root.llmBaseUrl,
      llmModelName: root.llmModelName,
      llmApiKey: root.llmApiKey,
    );
  }

  Future<bool> syncWithBackend() => ref.read(samesoulRootStateProvider).syncWithBackend();
  Future<void> refreshCheckpoints() => ref.read(samesoulRootStateProvider).refreshCheckpoints();

  void updateBackendConfig({
    required String baseUrl,
    required bool enabled,
    bool? sseEnabled,
  }) {
    ref.read(samesoulRootStateProvider).updateBackendConfig(
          baseUrl: baseUrl,
          enabled: enabled,
          sseEnabled: sseEnabled,
        );
  }
}

final backendGatewayProvider = NotifierProvider<BackendGatewayController, BackendGatewaySlice>(
  BackendGatewayController.new,
);
