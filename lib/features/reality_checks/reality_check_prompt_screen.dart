import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'reality_check_catalog.dart';
import 'reality_checks_controller.dart';

/// Opened from a reality-check notification. Walks through a full check:
/// the awareness question, questioning the moment, the user's own checks
/// done expecting them to work, then the mantra. There is deliberately no
/// "I'm awake" answer: concluding "I'm awake" becomes a habit that carries
/// into dreams too.
class RealityCheckPromptScreen extends ConsumerWidget {
  const RealityCheckPromptScreen({super.key});

  static const _questions = [
    'Does anything feel strange or look off?',
    'How did I get here? What was I doing two hours ago?',
    'Do I know what day it is, and should I really be here?',
    'Does this place look the way I remember it?',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final checks = ref.watch(realityChecksProvider).config.checks;
    final ordered = [
      for (final k in RealityCheckKind.values)
        if (checks.contains(k)) k,
    ];
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            Text('Am I dreaming?', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(
              'Ask it for real. Take the idea seriously that this could be '
              'a dream.',
              style: theme.textTheme.bodyLarge,
            ),
            const _Step('Question the moment'),
            for (final q in _questions)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.help_outline),
                title: Text(q),
              ),
            const _Step('Do your checks, expecting them to work'),
            for (final k in ordered)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(k.icon),
                title: Text(k.label),
                subtitle: Text(k.how),
              ),
            const _Step('Say your mantra'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  realityCheckMantra,
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Whatever the checks showed, don't tell yourself you're awake. "
              'End with the mantra instead.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/journal'),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 4),
    child: Text(
      label.toUpperCase(),
      style: Theme.of(context).textTheme.labelMedium
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}
