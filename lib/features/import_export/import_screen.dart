import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/theme/tokens.dart';
import 'import_candidate.dart';
import 'import_detector.dart';
import 'import_service.dart';
import 'parsers/generic_parser.dart';

enum _Step { pick, reading, mapping, preview, importing, done, error }

/// Import flow (spec §4.4, design system §7.4): pick → (map fields) →
/// preview → import → summary with Undo.
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  _Step _step = _Step.pick;
  String? _error;
  DetectedImport? _detected;
  FieldMapping? _mapping;
  ImportPlan? _plan;
  final Set<int> _selected = {};
  bool _includeDuplicates = false;
  ImportResult? _result;
  bool _undone = false;

  // Keep filters (spec §4.4.1).
  String? _label;
  String _keyword = '';
  DateTimeRange? _range;

  ImportService get _service => ref.read(importServiceProvider);

  Future<void> _pick() async {
    final paths = await ref.read(fileGatewayProvider).pickImportFiles();
    if (paths.isEmpty) return;
    await _detect(paths);
  }

  /// Detects and parses the copied files in the background.
  Future<void> _detect(List<String> paths) async {
    setState(() => _step = _Step.reading);
    final detected = await ImportDetector.detectInBackground(
      paths,
      ref.read(clockProvider)(),
    );
    if (!mounted) return;
    _detected = detected;
    if (detected.error != null) {
      setState(() {
        _error = detected.error;
        _step = _Step.error;
      });
    } else if (detected.kind == ImportKind.generic) {
      setState(() {
        _mapping = detected.suggestedMapping;
        _step = _Step.mapping;
      });
    } else {
      await _buildPlan(detected.candidates);
    }
  }

  Future<void> _buildPlan(List<ImportCandidate> candidates) async {
    final plan = await _service.plan(candidates);
    if (!mounted) return;
    final labels = {for (final c in candidates) ...c.labels};
    setState(() {
      _plan = plan;
      _selected
        ..clear()
        ..addAll([
          for (final (i, item) in plan.items.indexed)
            if (item.status != PlanStatus.skipped) i,
        ]);
      // Pre-select a label containing "dream" (spec §4.4.1).
      _label = labels
          .where((l) => l.toLowerCase().contains('dream'))
          .firstOrNull;
      _step = _Step.preview;
    });
  }

  bool _visible(ImportCandidate c) {
    if (_label != null && !c.labels.contains(_label)) return false;
    final k = _keyword.trim().toLowerCase();
    if (k.isNotEmpty &&
        !c.body.toLowerCase().contains(k) &&
        !(c.title?.toLowerCase().contains(k) ?? false)) {
      return false;
    }
    final r = _range;
    if (r != null &&
        (c.dreamDate.isBefore(r.start) || c.dreamDate.isAfter(r.end))) {
      return false;
    }
    return true;
  }

  List<int> get _toImport {
    final plan = _plan!;
    return [
      for (final (i, item) in plan.items.indexed)
        if (_selected.contains(i) &&
            _visible(item.candidate) &&
            (item.status == PlanStatus.add ||
                (item.status == PlanStatus.duplicate && _includeDuplicates)))
          i,
    ];
  }

  Future<void> _import() async {
    final plan = _plan!;
    final indices = _toImport;
    setState(() => _step = _Step.importing);
    try {
      final result = await _service.commit(
        [for (final i in indices) plan.items[i].candidate],
        zipPath: _detected?.zipPath,
        duplicates: [
          for (final item in plan.items)
            if (item.status == PlanStatus.duplicate) item.candidate,
        ],
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _step = _Step.done;
      });
    } catch (e) {
      // The transaction rolled back: nothing was written.
      if (!mounted) return;
      setState(() {
        _error = 'Import failed, nothing was changed. ($e)';
        _step = _Step.error;
      });
    }
  }

  Future<void> _undo() async {
    final id = _result?.batchId;
    if (id == null) return;
    await _service.undo(id);
    if (mounted) setState(() => _undone = true);
  }

  @override
  Widget build(BuildContext context) {
    final stepIndex = switch (_step) {
      _Step.pick || _Step.reading || _Step.error => 0,
      _Step.mapping => 1,
      _Step.preview || _Step.importing => 2,
      _Step.done => 3,
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('Import dreams'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: _step == _Step.reading || _step == _Step.importing
                ? null
                : (stepIndex + 1) / 4,
          ),
        ),
      ),
      body: switch (_step) {
        _Step.pick => _PickStep(onPick: _pick),
        _Step.reading => const _Busy('Reading file…'),
        _Step.importing => const _Busy('Importing…'),
        _Step.error => _ErrorStep(
          message: _error ?? 'Something went wrong.',
          onRetry: () => setState(() => _step = _Step.pick),
        ),
        _Step.mapping => _MappingStep(
          keys: _detected!.genericKeys,
          sample: _detected!.genericEntries.first,
          mapping: _mapping,
          onChanged: (m) => setState(() => _mapping = m),
          onNext: _mapping == null
              ? null
              : () => _buildPlan(
                  GenericParser.parse(
                    _detected!.genericEntries,
                    _mapping!,
                    ref.read(clockProvider)(),
                  ),
                ),
        ),
        _Step.preview => _previewStep(context),
        _Step.done => _doneStep(context),
      },
    );
  }

  Widget _previewStep(BuildContext context) {
    final plan = _plan!;
    final text = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final labels = {for (final i in plan.items) ...i.candidate.labels}.toList()
      ..sort();
    final visible = [
      for (final (i, item) in plan.items.indexed)
        if (_visible(item.candidate)) i,
    ];
    final count = _toImport.length;
    final dups = plan.count(PlanStatus.duplicate);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(Space.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${plan.items.length} notes found · '
                '${plan.count(PlanStatus.add)} new · $dups already in your journal · '
                '${plan.count(PlanStatus.skipped)} skipped',
                style: text.bodyMedium,
              ),
              if (plan.skippedAttachments > 0 || plan.dateFallbacks > 0)
                Padding(
                  padding: const EdgeInsets.only(top: Space.xs),
                  child: Text(
                    [
                      if (plan.skippedAttachments > 0)
                        '${plan.skippedAttachments} Keep attachments won’t be imported yet.',
                      if (plan.dateFallbacks > 0)
                        '${plan.dateFallbacks} entries have no readable date and will use today.',
                    ].join(' '),
                    style: text.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
              if (_detected?.kind == ImportKind.keep) ...[
                const SizedBox(height: Space.md),
                Wrap(
                  spacing: Space.sm,
                  runSpacing: Space.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (labels.isNotEmpty)
                      DropdownMenu<String?>(
                        label: const Text('Label'),
                        initialSelection: _label,
                        onSelected: (v) => setState(() => _label = v),
                        dropdownMenuEntries: [
                          const DropdownMenuEntry(
                            value: null,
                            label: 'All notes',
                          ),
                          for (final l in labels)
                            DropdownMenuEntry(value: l, label: l),
                        ],
                      ),
                    SizedBox(
                      width: 180,
                      child: TextField(
                        decoration: const InputDecoration(
                          labelText: 'Keyword',
                          prefixIcon: Icon(Icons.search_rounded),
                        ),
                        onChanged: (v) => setState(() => _keyword = v),
                      ),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.date_range_rounded, size: 18),
                      label: Text(
                        _range == null
                            ? 'Any date'
                            : '${DateFormat.yMMMd().format(_range!.start)} – ${DateFormat.yMMMd().format(_range!.end)}',
                      ),
                      onPressed: () async {
                        final r = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime(1970),
                          lastDate: DateTime.now(),
                          initialDateRange: _range,
                        );
                        setState(() => _range = r);
                      },
                    ),
                  ],
                ),
              ],
              if (dups > 0)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Import duplicates anyway'),
                  value: _includeDuplicates,
                  onChanged: (v) => setState(() => _includeDuplicates = v),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            itemCount: visible.length,
            itemBuilder: (context, n) {
              final i = visible[n];
              final item = plan.items[i];
              final c = item.candidate;
              final importable =
                  item.status == PlanStatus.add ||
                  (item.status == PlanStatus.duplicate && _includeDuplicates);
              return CheckboxListTile(
                value: importable && _selected.contains(i),
                onChanged: importable
                    ? (v) => setState(
                        () =>
                            v == true ? _selected.add(i) : _selected.remove(i),
                      )
                    : null,
                title: Text(
                  c.title ??
                      (c.body.trim().isEmpty
                          ? 'Untitled'
                          : c.body.trim().split('\n').first),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  [
                    DateFormat.yMMMd().format(c.dreamDate),
                    if (c.recordings.isNotEmpty)
                      '${c.recordings.length} voice note${c.recordings.length == 1 ? '' : 's'}',
                    if (item.reason != null) item.reason!,
                  ].join(' · '),
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(Space.lg),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: count == 0 ? null : _import,
                child: Text(
                  count == 1 ? 'Import 1 dream' : 'Import $count dreams',
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _doneStep(BuildContext context) {
    final r = _result!;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(Space.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            _undone ? Icons.undo_rounded : Icons.check_circle_outline_rounded,
            size: 56,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: Space.lg),
          Text(
            _undone
                ? 'Import undone'
                : r.added == 1
                ? '1 dream imported'
                : '${r.added} dreams imported',
            style: text.titleLarge,
          ),
          if (r.audioRestored > 0 && !_undone)
            Text('${r.audioRestored} voice notes restored'),
          const SizedBox(height: Space.xl),
          FilledButton(
            onPressed: () => context.go('/journal'),
            child: const Text('View journal'),
          ),
          if (r.batchId != null && !_undone)
            TextButton(onPressed: _undo, child: const Text('Undo import')),
          if (r.batchId != null && !_undone)
            Text(
              'You can undo this import from Settings for 24 hours.',
              style: text.bodySmall,
              textAlign: TextAlign.center,
            ),
        ],
      ),
    );
  }
}

class _PickStep extends StatelessWidget {
  const _PickStep({required this.onPick});
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(Space.xl),
      children: [
        Text('Bring your dreams in', style: text.headlineSmall),
        const SizedBox(height: Space.md),
        const Text(
          'Supported files:\n'
          '• A Dreams JSON or backup ZIP exported from this app\n'
          '• Google Keep from Google Takeout: the .zip, or the Keep .json files\n'
          '• Any other .json file with a list of entries (you map the fields)',
        ),
        const SizedBox(height: Space.md),
        Text(
          'You’ll see a preview before anything is added.',
          style: text.bodySmall,
        ),
        const SizedBox(height: Space.xl),
        FilledButton.icon(
          onPressed: onPick,
          icon: const Icon(Icons.file_open_rounded),
          label: const Text('Choose file'),
        ),
      ],
    );
  }
}

class _MappingStep extends StatelessWidget {
  const _MappingStep({
    required this.keys,
    required this.sample,
    required this.mapping,
    required this.onChanged,
    required this.onNext,
  });

  final List<String> keys;
  final Map<String, Object?> sample;
  final FieldMapping? mapping;
  final ValueChanged<FieldMapping?> onChanged;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final m = mapping;
    Widget field(
      String label,
      String? value,
      ValueChanged<String?> on, {
      bool required = false,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: Space.lg),
        child: DropdownMenu<String?>(
          width: double.infinity,
          label: Text(required ? '$label (required)' : label),
          initialSelection: value,
          onSelected: on,
          dropdownMenuEntries: [
            if (!required) const DropdownMenuEntry(value: null, label: '—'),
            for (final k in keys)
              DropdownMenuEntry(
                value: k,
                label: k,
                labelWidget: Text(
                  '$k  ·  ${'${sample[k] ?? ''}'.replaceAll('\n', ' ')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      );
    }

    FieldMapping withBody(String body) =>
        FieldMapping(body: body, title: m?.title, date: m?.date, tags: m?.tags);

    return ListView(
      padding: const EdgeInsets.all(Space.xl),
      children: [
        const Text('Which fields hold your dreams?'),
        const SizedBox(height: Space.lg),
        field(
          'Dream text',
          m?.body,
          (v) => onChanged(v == null ? null : withBody(v)),
          required: true,
        ),
        field(
          'Title',
          m?.title,
          (v) => m == null
              ? null
              : onChanged(
                  FieldMapping(
                    body: m.body,
                    title: v,
                    date: m.date,
                    tags: m.tags,
                  ),
                ),
        ),
        field(
          'Date',
          m?.date,
          (v) => m == null
              ? null
              : onChanged(
                  FieldMapping(
                    body: m.body,
                    title: m.title,
                    date: v,
                    tags: m.tags,
                  ),
                ),
        ),
        field(
          'Tags',
          m?.tags,
          (v) => m == null
              ? null
              : onChanged(
                  FieldMapping(
                    body: m.body,
                    title: m.title,
                    date: m.date,
                    tags: v,
                  ),
                ),
        ),
        FilledButton(onPressed: onNext, child: const Text('Preview')),
      ],
    );
  }
}

class _Busy extends StatelessWidget {
  const _Busy(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator.adaptive(),
        const SizedBox(height: Space.lg),
        Text(label),
      ],
    ),
  );
}

class _ErrorStep extends StatelessWidget {
  const _ErrorStep({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Space.xl),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.error_outline_rounded,
          size: 48,
          color: Theme.of(context).colorScheme.error,
        ),
        const SizedBox(height: Space.lg),
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: Space.lg),
        TextButton(
          onPressed: onRetry,
          child: const Text('Choose another file'),
        ),
      ],
    ),
  );
}
