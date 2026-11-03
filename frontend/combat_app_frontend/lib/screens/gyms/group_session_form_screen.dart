import 'package:flutter/material.dart';

import '../../core/api_exception.dart';
import '../../l10n/app_localizations.dart';
import '../../services/gym_service.dart';
import '../search/widgets/search_helpers.dart';

/// "15" / "12.50" / "12,5" euros → cents; null when blank; -1 when invalid.
int? parsePriceCents(String raw) {
  final text = raw.trim().replaceAll(',', '.');
  if (text.isEmpty) return null;
  final value = double.tryParse(text);
  if (value == null || value < 0) return -1;
  return (value * 100).round();
}

/// Schedule a group session (class) for a gym the person owns.
class GroupSessionFormScreen extends StatefulWidget {
  final int gymId;
  final List<String> gymSports;
  const GroupSessionFormScreen({super.key, required this.gymId, this.gymSports = const []});

  @override
  State<GroupSessionFormScreen> createState() => _GroupSessionFormScreenState();
}

class _GroupSessionFormScreenState extends State<GroupSessionFormScreen> {
  static const _levels = ['low', 'moderate', 'intense', 'elite'];

  final _title = TextEditingController();
  final _category = TextEditingController();
  final _description = TextEditingController();
  final _duration = TextEditingController(text: '60');
  final _capacity = TextEditingController(text: '12');
  final _price = TextEditingController();
  final _place = TextEditingController();
  String _intensity = 'moderate';
  String? _sport; // null = inherit the gym's sports
  DateTime? _date;
  TimeOfDay? _time;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_title, _category, _description, _duration, _capacity, _price, _place]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    if (_title.text.trim().length < 2) {
      showMessage(context, l10n.openMatTitleError);
      return;
    }
    if (_date == null || _time == null) {
      showMessage(context, l10n.openMatDateError);
      return;
    }
    final startsAt = DateTime(_date!.year, _date!.month, _date!.day, _time!.hour, _time!.minute);
    if (!startsAt.isAfter(DateTime.now())) {
      showMessage(context, l10n.sessionFutureError);
      return;
    }
    final minutes = int.tryParse(_duration.text.trim());
    if (minutes == null || minutes < 15 || minutes > 480) {
      showMessage(context, l10n.sessionDurationError);
      return;
    }
    final capacity = int.tryParse(_capacity.text.trim());
    if (capacity == null || capacity < 1 || capacity > 500) {
      showMessage(context, l10n.sessionCapacityError);
      return;
    }
    final price = parsePriceCents(_price.text);
    if (price == -1) {
      showMessage(context, l10n.sessionPriceError);
      return;
    }

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await GymService().createSession(
        widget.gymId,
        title: _title.text,
        category: _category.text,
        description: _description.text,
        sport: _sport,
        startsAt: startsAt,
        durationMinutes: minutes,
        intensity: _intensity,
        capacity: capacity,
        priceCents: price,
        locationOverride: _place.text,
      );
      navigator.pop(true);
      messenger.showSnackBar(SnackBar(content: Text(l10n.sessionCreated)));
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

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), onPressed: _saving ? null : () => Navigator.of(context).pop()),
        title: Text(l10n.sessionFormTitle),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _title,
                maxLength: 150,
                decoration: InputDecoration(labelText: l10n.openMatTitleLabel, counterText: ''),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _category,
                maxLength: 60,
                decoration: InputDecoration(labelText: l10n.sessionCategoryLabel, counterText: ''),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _description,
                maxLength: 2000,
                maxLines: 3,
                decoration: InputDecoration(labelText: l10n.gymDescriptionLabel, alignLabelWithHint: true),
              ),
              if (widget.gymSports.length > 1) ...[
                const SizedBox(height: 8),
                Text(l10n.sessionSportLabel, style: theme.textTheme.labelLarge),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(l10n.sessionSportAll),
                      selected: _sport == null,
                      onSelected: (_) => setState(() => _sport = null),
                    ),
                    for (final s in widget.gymSports)
                      ChoiceChip(
                        label: Text(sportNameFor(l10n, s)),
                        selected: _sport == s,
                        onSelected: (_) => setState(() => _sport = s),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final now = DateTime.now();
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _date ?? now,
                          firstDate: now,
                          lastDate: now.add(const Duration(days: 365)),
                        );
                        if (d != null) setState(() => _date = d);
                      },
                      icon: const Icon(Icons.event, size: 18),
                      label: Text(_date == null ? l10n.sparringPickDate : MaterialLocalizations.of(context).formatMediumDate(_date!),
                          overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final t = await showTimePicker(context: context, initialTime: _time ?? const TimeOfDay(hour: 18, minute: 0));
                        if (t != null) setState(() => _time = t);
                      },
                      icon: const Icon(Icons.schedule, size: 18),
                      label: Text(_time == null ? l10n.sparringPickTime : formatTime(context, _time!)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _duration,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: l10n.trainingDurationLabel),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _capacity,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: l10n.sessionCapacityLabel),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(l10n.sessionIntensityLabel, style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final level in _levels)
                    ChoiceChip(
                      label: Text(intensityLabel(l10n, level)),
                      selected: _intensity == level,
                      onSelected: (_) => setState(() => _intensity = level),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: l10n.sessionPriceLabel, prefixIcon: const Icon(Icons.euro)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _place,
                maxLength: 200,
                decoration: InputDecoration(
                  labelText: l10n.placeOverrideLabel,
                  prefixIcon: const Icon(Icons.place_outlined),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                child: _saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(l10n.sessionCreateAction, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.6)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
