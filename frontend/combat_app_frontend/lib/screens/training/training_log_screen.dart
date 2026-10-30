import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import '../../l10n/app_localizations.dart';
import '../../models/gym_model.dart';
import '../../models/training_session_model.dart';
import '../../providers/post_provider.dart';
import '../../providers/training_provider.dart';
import '../../services/gym_service.dart';
import '../profile/widgets/profile_labels.dart';
import '../search/widgets/search_helpers.dart';

/// Log (or plan) a training session — port of the prototype's
/// `WorkoutLogModal`. Calories and rounds from the prototype are left out
/// (the backend has nowhere to store them). A date in the future plans the
/// session so a reminder can be attached to it.
class TrainingLogScreen extends ConsumerStatefulWidget {
  const TrainingLogScreen({super.key});

  @override
  ConsumerState<TrainingLogScreen> createState() => _TrainingLogScreenState();
}

class _TrainingLogScreenState extends ConsumerState<TrainingLogScreen> {
  TrainingSessionType _type = TrainingSessionType.technique;
  final _duration = TextEditingController(text: '60');
  final _notes = TextEditingController();
  int? _intensity = 3;
  int? _gymId;
  List<GymModel> _gyms = const [];
  late DateTime _when = DateTime.now();
  bool _share = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadGyms();
  }

  @override
  void dispose() {
    _duration.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _loadGyms() async {
    try {
      final gyms = await GymService().list(limit: 50);
      if (mounted) setState(() => _gyms = gyms);
    } catch (_) {
      // Optional field.
    }
  }

  bool get _isFuture => _when.isAfter(DateTime.now());

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _when,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _when = DateTime(picked.year, picked.month, picked.day, _when.hour, _when.minute));
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_when));
    if (picked != null) {
      setState(() => _when = DateTime(_when.year, _when.month, _when.day, picked.hour, picked.minute));
    }
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final minutes = int.tryParse(_duration.text.trim());
    if (minutes == null || minutes < 1 || minutes > 1440) {
      showMessage(context, l10n.trainingDurationError);
      return;
    }

    setState(() => _saving = true);
    try {
      final notes = _notes.text.trim();
      await ref.read(trainingProvider.notifier).create(
            type: _type,
            durationMinutes: minutes,
            intensity: _intensity,
            notes: notes,
            sessionDate: _when,
            gymId: _gymId,
          );

      var shared = true;
      if (_share && !_isFuture) {
        final lines = <String>[
          '🏋️ ${trainingSessionTypeLabel(l10n, _type)} · ${l10n.trainingMinutes(minutes)}'
              '${_intensity != null ? ' · ${l10n.trainingIntensityValue(_intensity!)}' : ''}',
          if (notes.isNotEmpty) '\n$notes',
        ];
        shared = await ref.read(feedProvider.notifier).createPost(content: lines.join('\n'), tags: 'training');
      }

      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(shared ? l10n.trainingSaved : l10n.trainingSavedNotShared)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, e is ApiException ? e.message : e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), onPressed: _saving ? null : () => Navigator.of(context).pop()),
        title: Text(l10n.trainingLogTitle),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.trainingTypeLabel, style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final t in TrainingSessionType.values)
                    ChoiceChip(
                      label: Text(trainingSessionTypeLabel(l10n, t)),
                      selected: _type == t,
                      onSelected: (_) => setState(() => _type = t),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _duration,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.trainingDurationLabel, prefixIcon: const Icon(Icons.timer_outlined)),
              ),
              const SizedBox(height: 16),
              Text(l10n.trainingIntensityLabel, style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (var i = 1; i <= 5; i++)
                    ChoiceChip(
                      label: Text('$i'),
                      selected: _intensity == i,
                      onSelected: (v) => setState(() => _intensity = v ? i : null),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int?>(
                initialValue: _gymId,
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.sparringGymLabel, prefixIcon: const Icon(Icons.fitness_center)),
                items: [
                  DropdownMenuItem<int?>(value: null, child: Text(l10n.sparringNoGym)),
                  for (final g in _gyms) DropdownMenuItem<int?>(value: g.id, child: Text(g.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _gymId = v),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.event, size: 18),
                      label: Text(MaterialLocalizations.of(context).formatMediumDate(_when), overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.schedule, size: 18),
                      label: Text(formatTime(context, TimeOfDay.fromDateTime(_when))),
                    ),
                  ),
                ],
              ),
              if (_isFuture)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(l10n.trainingPlannedHint, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                ),
              const SizedBox(height: 16),
              TextField(
                controller: _notes,
                maxLength: 1000,
                maxLines: 4,
                decoration: InputDecoration(labelText: l10n.trainingNotesLabel, alignLabelWithHint: true),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _share && !_isFuture,
                onChanged: _isFuture ? null : (v) => setState(() => _share = v),
                title: Text(l10n.trainingShareToFeed),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                child: _saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(_isFuture ? l10n.trainingPlanAction : l10n.trainingSaveAction,
                        style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.6)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
