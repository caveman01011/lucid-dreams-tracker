import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/theme/dream_colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/formatting.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/dream_repository.dart';
import '../../models/enums.dart';
import '../import_export/export_actions.dart';
import '../journal/journal_controller.dart';
import '../playback/player_controller.dart';
import '../playback/voice_note_player.dart';

/// Dream detail and edit in one screen (spec §4.1 text flow, §4.2 detail;
/// design system §7.3). There is no Save button: text autosaves after two
/// seconds of idle typing and when leaving; everything else saves at once.
///
/// With [dreamId] null the screen is a new text capture: the dream row is
/// created on the first change, and an empty dream is never kept.
class DreamEditorScreen extends ConsumerStatefulWidget {
  const DreamEditorScreen({super.key, this.dreamId});
  final String? dreamId;

  @override
  ConsumerState<DreamEditorScreen> createState() => _DreamEditorScreenState();
}

class _DreamEditorScreenState extends ConsumerState<DreamEditorScreen> {
  static const autosaveDelay = Duration(seconds: 2);

  late final DreamRepository _repo;
  late final PlayerController _player;
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _bodyFocus = FocusNode();
  Timer? _debounce;
  String? _id;
  bool _loaded = false;
  bool _dirtyText = false;
  Future<String>? _creating;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(dreamRepositoryProvider);
    _player = ref.read(playerProvider.notifier);
    _id = widget.dreamId;
    if (_id == null) {
      _loaded = true;
    } else {
      _load();
    }
    _title.addListener(_onTextChanged);
    _body.addListener(_onTextChanged);
  }

  Future<void> _load() async {
    final entry = await _repo.getDream(_id!);
    if (!mounted) return;
    if (entry != null) {
      _title.text = entry.dream.title ?? '';
      _body.text = entry.dream.body;
    }
    _dirtyText = false;
    setState(() => _loaded = true);
  }

  void _onTextChanged() {
    if (!_loaded) return;
    _dirtyText = true;
    _debounce?.cancel();
    _debounce = Timer(autosaveDelay, _saveText);
  }

  /// Creates the dream row the first time something is entered.
  Future<String> _ensureId() async {
    if (_id != null) return _id!;
    _creating ??= _repo.createDream().then((id) {
      _id = id;
      if (mounted) setState(() {});
      return id;
    });
    return _creating!;
  }

  Future<void> _saveText() async {
    if (!_dirtyText) return;
    _dirtyText = false;
    final title = _title.text.trim();
    if (_id == null && title.isEmpty && _body.text.trim().isEmpty) return;
    final id = await _ensureId();
    await _repo.updateDream(
      id,
      DreamsCompanion(
        title: Value(title.isEmpty ? null : title),
        body: Value(_body.text),
      ),
    );
  }

  Future<void> _update(DreamsCompanion changes) async {
    await _saveText();
    final id = await _ensureId();
    await _repo.updateDream(id, changes);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    // Playback stops when leaving the dream (spec §4.3).
    unawaited(_player.stop());
    // Leaving the screen always saves (spec §4.1), then drops an empty dream.
    final repo = _repo;
    final pending = _saveText();
    final id = _id;
    final creating = _creating;
    unawaited(
      pending.then((_) async {
        final finalId = id ?? await creating;
        if (finalId != null) await repo.discardIfEmpty(finalId);
      }),
    );
    _title.dispose();
    _body.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entry = _id == null ? null : ref.watch(dreamProvider(_id!)).value;
    final d = entry?.dream;
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final cs = theme.colorScheme;
    final dreamTheme = context.dream;
    final now = ref.watch(clockProvider)();
    final dreamDate = d?.dreamDate ?? DateTime(now.year, now.month, now.day);

    if (!_loaded) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (_id != null && widget.dreamId != null && entry == null) {
      final async = ref.watch(dreamProvider(_id!));
      if (!async.isLoading) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('This dream no longer exists.')),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          vhsStamp(d?.createdAt ?? now),
          style: text.labelMedium?.copyWith(color: cs.tertiary),
        ),
        actions: [
          IconButton(
            tooltip: d?.isFavorite ?? false
                ? 'Remove from favorites'
                : 'Add to favorites',
            isSelected: d?.isFavorite ?? false,
            icon: const Icon(Icons.star_outline_rounded),
            selectedIcon: Icon(Icons.star_rounded, color: cs.secondary),
            onPressed: () => _update(
              DreamsCompanion(isFavorite: Value(!(d?.isFavorite ?? false))),
            ),
          ),
          MenuAnchor(
            builder: (context, menu, _) => IconButton(
              tooltip: 'More',
              icon: const Icon(Icons.more_vert_rounded),
              onPressed: () => menu.isOpen ? menu.close() : menu.open(),
            ),
            menuChildren: [
              MenuItemButton(
                leadingIcon: const Icon(Icons.data_object_rounded),
                onPressed: entry == null
                    ? null
                    : () async {
                        await _saveText();
                        if (!context.mounted) return;
                        final fresh = await _repo.getDream(entry.id);
                        if (fresh == null || !context.mounted) return;
                        await runExport(
                          context,
                          ref,
                          (s) => s.exportJson([fresh]),
                          title: 'dream',
                        );
                      },
                child: const Text('Export as JSON'),
              ),
              if (entry?.recordings.any((r) => r.relativePath != null) ?? false)
                MenuItemButton(
                  leadingIcon: const Icon(Icons.audio_file_outlined),
                  onPressed: () => runExport(
                    context,
                    ref,
                    (s) => s.exportDreamVoiceNotes(entry!),
                    title: 'voice notes',
                  ),
                  child: const Text('Download voice notes'),
                ),
              MenuItemButton(
                leadingIcon: const Icon(Icons.delete_outline_rounded),
                onPressed: _id == null ? null : _delete,
                child: const Text('Delete'),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.lg,
          Space.sm,
          Space.lg,
          Space.xxxl,
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: const Icon(Icons.nightlight_round, size: 18),
              label: Text(
                'Night of ${DateFormat('EEE d MMM y').format(dreamDate)}',
              ),
              tooltip: 'Change the night this dream belongs to',
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: dreamDate,
                  firstDate: DateTime(1970),
                  lastDate: now,
                  helpText: 'Night of (wake-up date)',
                );
                if (picked != null) {
                  await _update(DreamsCompanion(dreamDate: Value(picked)));
                }
              },
            ),
          ),
          Hero(
            tag: 'dream-title-${_id ?? 'new'}',
            child: Material(
              type: MaterialType.transparency,
              child: TextField(
                controller: _title,
                style: text.headlineMedium,
                maxLength: 120,
                maxLines: null,
                textCapitalization: TextCapitalization.sentences,
                decoration: _bare(context, 'Title (optional)'),
                buildCounter: (
                  _, {
                  required currentLength,
                  required isFocused,
                  maxLength,
                }) => null,
              ),
            ),
          ),
          TextField(
            controller: _body,
            focusNode: _bodyFocus,
            autofocus: widget.dreamId == null,
            style: dreamTheme.dreamBody,
            maxLines: null,
            minLines: 6,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            decoration: _bare(context, 'What did you dream?'),
          ),
          const SizedBox(height: Space.md),
          for (final (i, r) in (entry?.recordings ?? const []).indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.sm),
              child: VoiceNotePlayer(
                recording: r,
                index: i,
                onDelete: () => _deleteRecording(r.id),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              onPressed: _addVoiceNote,
              icon: const Icon(Icons.mic_rounded),
              label: Text(
                (entry?.recordings.isEmpty ?? true)
                    ? 'Add voice note'
                    : 'Add another voice note',
              ),
            ),
          ),
          const SizedBox(height: Space.lg),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              FilterChip(
                label: const Text('✦ Lucid'),
                selected: d?.isLucid ?? false,
                onSelected: (v) => _update(DreamsCompanion(isLucid: Value(v))),
              ),
              FilterChip(
                label: const Text('Nightmare'),
                selected: d?.isNightmare ?? false,
                onSelected: (v) =>
                    _update(DreamsCompanion(isNightmare: Value(v))),
              ),
              FilterChip(
                label: const Text('Recurring'),
                selected: d?.isRecurring ?? false,
                onSelected: (v) =>
                    _update(DreamsCompanion(isRecurring: Value(v))),
              ),
            ],
          ),
          const SizedBox(height: Space.lg),
          _SectionLabel('Tags'),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              for (final t in entry?.tags ?? const <String>[])
                InputChip(
                  label: Text(t),
                  onDeleted: () =>
                      _repo.setTags(_id!, entry!.tags.where((x) => x != t)),
                  deleteButtonTooltipMessage: 'Remove tag $t',
                ),
              ActionChip(
                avatar: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tag'),
                onPressed: () => _addTag(entry?.tags ?? const []),
              ),
            ],
          ),
          const SizedBox(height: Space.lg),
          _SectionLabel('Mood'),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              for (final m in Mood.values)
                ChoiceChip(
                  label: Text(_moodLabel(m)),
                  selected: d?.mood == m,
                  onSelected: (sel) =>
                      _update(DreamsCompanion(mood: Value(sel ? m : null))),
                ),
            ],
          ),
          const SizedBox(height: Space.lg),
          _RatingSlider(
            label: 'Vividness',
            value: d?.vividness,
            min: 1,
            max: 5,
            onChanged: (v) => _update(DreamsCompanion(vividness: Value(v))),
          ),
          _RatingSlider(
            label: 'Lucidity',
            value: d?.lucidity,
            min: 0,
            max: 5,
            onChanged: (v) => _update(DreamsCompanion(lucidity: Value(v))),
          ),
        ],
      ),
    );
  }

  InputDecoration _bare(BuildContext context, String hint) => InputDecoration(
    hintText: hint,
    filled: false,
    border: InputBorder.none,
    focusedBorder: UnderlineInputBorder(
      borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
    ),
    contentPadding: const EdgeInsets.symmetric(vertical: Space.md),
  );

  Future<void> _addTag(List<String> current) async {
    final controller = TextEditingController();
    final name = await showAdaptiveDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add tag'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: 'e.g. flying'),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    // The controller is left to GC: the dialog may still be animating out.
    if (name == null || name.trim().isEmpty) return;
    await _saveText();
    final id = await _ensureId();
    await _repo.setTags(id, [...current, name]);
  }

  Future<void> _addVoiceNote() async {
    await _saveText();
    final id = await _ensureId();
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    await context.push('/capture?mode=voice&autostart=1&dream=$id');
  }

  Future<void> _deleteRecording(String recordingId) async {
    final ok = await showAdaptiveDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this voice note?'),
        content: const Text(
          'The audio file is erased from this device right away.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (ref.read(playerProvider).recordingId == recordingId) {
      await _player.stop();
    }
    await _repo.deleteRecording(recordingId);
  }

  Future<void> _delete() async {
    final id = _id;
    if (id == null) return;
    _debounce?.cancel();
    await _saveText();
    await _repo.moveToTrash(id);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final repo = _repo;
    context.pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Moved to Recently deleted'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => repo.restore(id),
          ),
        ),
      );
  }
}

String _moodLabel(Mood m) => switch (m) {
  Mood.veryNegative => 'Awful',
  Mood.negative => 'Bad',
  Mood.neutral => 'Neutral',
  Mood.positive => 'Good',
  Mood.veryPositive => 'Wonderful',
};

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.sm),
    child: Text(
      label.toUpperCase(),
      style: Theme.of(context).textTheme.labelMedium
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

/// Optional 0–5 / 1–5 rating with a stock [Slider] (blueprint §9.1). The
/// value is saved when the drag ends, not on every tick.
class _RatingSlider extends StatefulWidget {
  const _RatingSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int? value;
  final int min;
  final int max;
  final ValueChanged<int?> onChanged;

  @override
  State<_RatingSlider> createState() => _RatingSliderState();
}

class _RatingSliderState extends State<_RatingSlider> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final shown = _drag?.round() ?? widget.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _SectionLabel(widget.label)),
            Text(
              shown == null ? '–' : '$shown / ${widget.max}',
              style: text.labelMedium,
            ),
            if (widget.value != null)
              IconButton(
                tooltip: 'Clear ${widget.label}',
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () => widget.onChanged(null),
              ),
          ],
        ),
        Slider(
          value: _drag ?? (widget.value ?? widget.min).toDouble(),
          min: widget.min.toDouble(),
          max: widget.max.toDouble(),
          divisions: widget.max - widget.min,
          label: shown?.toString(),
          semanticFormatterCallback: (v) =>
              '${widget.label} ${v.round()} of ${widget.max}',
          onChanged: (v) => setState(() => _drag = v),
          onChangeEnd: (v) {
            setState(() => _drag = null);
            widget.onChanged(v.round());
          },
        ),
      ],
    );
  }
}
