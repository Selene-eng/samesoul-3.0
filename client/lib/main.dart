import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/main_shell.dart';
import 'core/providers/samesoul_providers.dart';
import 'core/state/app_state.dart';
import 'core/theme/samesoul_theme.dart';
import 'features/onboarding/onboarding_screens.dart';

void main() {
  runApp(const Samesoul3App());
}

class Samesoul3App extends StatelessWidget {
  const Samesoul3App({super.key});

  @override
  Widget build(BuildContext context) {
    return const ProviderScope(
      child: _RiverpodAppBridge(),
    );
  }
}

class _RiverpodAppBridge extends ConsumerWidget {
  const _RiverpodAppBridge();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rootState = ref.watch(samesoulRootStateProvider);
    return SamesoulScope(
      notifier: rootState,
      child: MaterialApp(
        title: 'Samesoul 3.0',
        debugShowCheckedModeBanner: false,
        theme: SamesoulTheme.light(),
        home: const _RootRouter(),
      ),
    );
  }
}

class _RootRouter extends ConsumerWidget {
  const _RootRouter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showOnboarding = ref.watch(
      samesoulRootStateProvider.select((s) => s.showOnboarding),
    );
    return showOnboarding ? const OnboardingFlowScreen() : const MainShell();
  }
}
