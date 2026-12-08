/// Samesoul 3.0 生产后端网关配置
class SamesoulApiConfig {
  const SamesoulApiConfig._();

  static const String defaultBaseUrl = String.fromEnvironment(
    'SAMESOUL_API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  static String health(String base) => '${_trim(base)}/health';
  static String bootstrap(String base) => '${_trim(base)}/v1/bootstrap';
  static String verifyConnector(String base, String id) => '${_trim(base)}/v1/connectors/${Uri.encodeComponent(id)}/verify';
  static String chatTurn(String base) => '${_trim(base)}/v1/chat/turn';
  static String chatStream(String base) => '${_trim(base)}/v1/chat/stream';
  static String videoTasks(String base) => '${_trim(base)}/v1/videos/tasks';
  static String videoTaskDetail(String base, String taskId) => '${_trim(base)}/v1/videos/tasks/$taskId';
  static String promoteDraftVideo(String base, String taskId) => '${_trim(base)}/v1/videos/tasks/$taskId/promote-draft';
  static String checkpoints(String base, String sessionId) => '${_trim(base)}/v1/checkpoints/$sessionId';
  static String resolveApproval(String base, String id) => '${_trim(base)}/v1/approvals/$id/resolve';
  static String forYouFeedback(String base, String id) => '${_trim(base)}/v1/for-you/$id/feedback';

  static String _trim(String url) => url.trim().replaceAll(RegExp(r'/+$'), '');
}
