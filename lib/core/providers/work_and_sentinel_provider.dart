import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/work_models.dart';
import 'samesoul_providers.dart';

class WorkAndSentinelSlice {
  const WorkAndSentinelSlice({
    required this.approvals,
    required this.pendingApprovalCount,
    required this.promises,
    required this.sandboxTasks,
    required this.museTrackedGoals,
    required this.spaces,
    required this.taskViewMode,
    required this.morningBriefSchedule,
    required this.eveningBriefSchedule,
  });

  final List<ApprovalItem> approvals;
  final int pendingApprovalCount;
  final List<PromiseItem> promises;
  final List<CloudSandboxTask> sandboxTasks;
  final List<MuseTrackedGoalItem> museTrackedGoals;
  final List<SpaceItem> spaces;
  final int taskViewMode;
  final String morningBriefSchedule;
  final String eveningBriefSchedule;
}

class WorkAndSentinelController extends Notifier<WorkAndSentinelSlice> {
  @override
  WorkAndSentinelSlice build() {
    final root = ref.watch(samesoulRootStateProvider);
    return WorkAndSentinelSlice(
      approvals: root.approvals,
      pendingApprovalCount: root.pendingApprovalCount,
      promises: root.promises,
      sandboxTasks: root.sandboxTasks,
      museTrackedGoals: root.museTrackedGoals,
      spaces: root.spaces,
      taskViewMode: root.taskViewMode,
      morningBriefSchedule: root.morningBriefSchedule,
      eveningBriefSchedule: root.eveningBriefSchedule,
    );
  }

  void resolveApproval(String id, String resolutionText) =>
      ref.read(samesoulRootStateProvider).resolveApproval(id, resolutionText);

  void togglePromiseDone(String id) =>
      ref.read(samesoulRootStateProvider).togglePromiseDone(id);

  void addSandboxWatchTask(String title) =>
      ref.read(samesoulRootStateProvider).addSandboxWatchTask(title);
}

final workAndSentinelProvider = NotifierProvider<WorkAndSentinelController, WorkAndSentinelSlice>(
  WorkAndSentinelController.new,
);
