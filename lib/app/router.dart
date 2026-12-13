import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/capture/capture_screen.dart';
import '../features/settings/ember_at_wake.dart';
import '../features/dream/dream_editor_screen.dart';
import '../features/journal/journal_screen.dart';
import '../features/import_export/import_export_screen.dart';
import '../features/import_export/import_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/reality_checks/reality_check_prompt_screen.dart';
import '../features/reality_checks/reality_checks_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/settings/trash_screen.dart';
import 'deep_links.dart';
import 'home_shell.dart';
import 'providers.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/journal',
    redirect: (context, state) {
      // Widget / notification / shortcut URIs arrive with our custom scheme.
      final mapped = routeForDeepLink(state.uri);
      if (mapped != null) return mapped;
      // First launch: three skippable onboarding screens (spec §4.8).
      final onboarded = ref.read(onboardingDoneProvider);
      if (!onboarded && state.uri.path != '/onboarding') return '/onboarding';
      if (state.uri.path == '/' || state.uri.path.isEmpty) return '/journal';
      return null;
    },
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/journal',
                builder: (context, state) => const JournalScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
                routes: [
                  GoRoute(
                    path: 'trash',
                    builder: (context, state) => const TrashScreen(),
                  ),
                  GoRoute(
                    path: 'import-export',
                    builder: (context, state) => const ImportExportScreen(),
                    routes: [
                      GoRoute(
                        path: 'import',
                        builder: (context, state) => const ImportScreen(),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'reality-checks',
                    builder: (context, state) => const RealityChecksScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/capture',
        pageBuilder: (context, state) {
          final q = state.uri.queryParameters;
          if (q['mode'] != 'voice') {
            // Text-first flow: cursor in the body, keyboard open (spec §4.1).
            return MaterialPage(
              key: state.pageKey,
              fullscreenDialog: true,
              child: const EmberAtWake(child: DreamEditorScreen()),
            );
          }
          return MaterialPage(
            key: state.pageKey,
            fullscreenDialog: true,
            child: EmberAtWake(
              child: CaptureScreen(
                mode: q['mode'] == 'voice'
                    ? CaptureMode.voice
                    : CaptureMode.text,
                autostart: q['autostart'] == '1',
                dreamId: q['dream'],
              ),
            ),
          );
        },
      ),
      GoRoute(
        path: '/reality-check',
        pageBuilder: (context, state) => MaterialPage(
          key: state.pageKey,
          fullscreenDialog: true,
          child: const RealityCheckPromptScreen(),
        ),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/dream/:id',
        builder: (context, state) =>
            DreamEditorScreen(dreamId: state.pathParameters['id']),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
