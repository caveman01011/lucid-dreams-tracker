import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/dream_colors.dart';
import '../../core/theme/tokens.dart';

/// Journal home (design system §7.1). The list arrives in M1; for now this is
/// the sky header and the empty state.
class JournalScreen extends StatelessWidget {
  const JournalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final dream = context.dream;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: const Text('Journal'),
            flexibleSpace: DecoratedBox(
              decoration: BoxDecoration(gradient: dream.sky),
            ),
          ),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.all(Space.xl),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('good morning, dreamer', style: dream.accent),
                  const SizedBox(height: Space.lg),
                  Text(
                    'Your first dream goes here',
                    style: text.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'record',
        onPressed: () => context.push('/capture?mode=voice&autostart=1'),
        icon: const Icon(Icons.mic_rounded),
        label: const Text('Record'),
      ),
    );
  }
}
