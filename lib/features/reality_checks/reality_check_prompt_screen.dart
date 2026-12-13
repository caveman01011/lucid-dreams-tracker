import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Opened from a reality-check notification: a calm moment to actually do
/// the check instead of just dismissing it.
class RealityCheckPromptScreen extends StatelessWidget {
  const RealityCheckPromptScreen({super.key});

  static const _checks = [
    (Icons.back_hand_outlined, 'Look at your hands', 'Count your fingers.'),
    (Icons.menu_book_outlined, 'Read something twice', 'Does the text change?'),
    (Icons.air, 'Pinch your nose', 'Can you still breathe through it?'),
    (Icons.history, 'How did you get here?', 'Trace the last few minutes.'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('Are you dreaming?', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(
              'Stop for a moment and really check. The habit you build '
              'here is the one that shows up in your dreams.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            for (final (icon, title, subtitle) in _checks)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(icon),
                title: Text(title),
                subtitle: Text(subtitle),
              ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/journal'),
              child: const Text("I'm awake"),
            ),
          ],
        ),
      ),
    );
  }
}
