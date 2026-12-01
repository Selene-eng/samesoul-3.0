import 'package:flutter/material.dart';
import 'app/main_shell.dart';
import 'core/state/app_state.dart';
import 'core/theme/samesoul_theme.dart';
import 'features/onboarding/onboarding_screens.dart';

void main() {
  runApp(const Samesoul3App());
}

class Samesoul3App extends StatefulWidget {
  const Samesoul3App({super.key});

  @override
  State<Samesoul3App> createState() => _Samesoul3AppState();
}

class _Samesoul3AppState extends State<Samesoul3App> {
  final SamesoulAppState _state = SamesoulAppState();

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SamesoulScope(
      notifier: _state,
      child: MaterialApp(
        title: 'Samesoul 3.0',
        debugShowCheckedModeBanner: false,
        theme: SamesoulTheme.light(),
        home: const _RootRouter(),
      ),
    );
  }
}

class _RootRouter extends StatelessWidget {
  const _RootRouter();

  @override
  Widget build(BuildContext context) {
    final state = SamesoulScope.of(context);
    return state.showOnboarding ? const OnboardingFlowScreen() : const MainShell();
  }
}
