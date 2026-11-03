import 'package:flutter/material.dart';

import '../../core/api_exception.dart';
import '../../l10n/app_localizations.dart';
import '../../services/gym_service.dart';
import '../search/widgets/search_helpers.dart';

/// Schedule an open mat for a gym the person owns: one-time (date + time) or
/// repeating every week (weekday + start/end time).
class OpenMatFormScreen extends StatefulWidget {
  final int gymId;
  const OpenMatFormScreen({super.key, required this.gymId});

  @override
  State<OpenMatFormScreen> createState() => _OpenMatFormScreenState();
}

class _OpenMatFormScreenState extends State<OpenMatFormScreen> {
  static const _days = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];

  final _title = TextEditingController();
  final _description = TextEditingController();
  final _place = TextEditingController();
  bool _recurring = false;
  DateTime? _date;
  TimeOfDay? _time; // one-time start
  String _day = 'saturday';
  TimeOfDay? _start;
  TimeOfDay? _end;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _place.dispose();
    super.dispose();
  }

  static String _hms(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

  Future<TimeOfDay?> _pickTime(TimeOfDay? initial) =>
      showTimePicker(context: context, initialTime: initial ?? const TimeOfDay(hour: 10, minute: 0));

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    if (_title.text.trim().length < 2) {
      showMessage(context, l10n.openMatTitleError);
      return;
    }

    DateTime? event;
    if (_recurring) {
      if (_start == null) {
        showMessage(context, l10n.openMatStartError);
        return;
      }
      if (_end != null && (_end!.hour * 60 + _end!.minute) <= (_start!.hour * 60 + _start!.minute)) {
        showMessage(context, l10n.openMatEndError);
        return;
      }
    } else {
      if (_date == null || _time == null) {
        showMessage(context, l10n.openMatDateError);
        return;
      }
      event = DateTime(_date!.year, _date!.month, _date!.day, _time!.hour, _time!.minute);
    }

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await GymService().createOpenMat(
        widget.gymId,
        title: _title.text,
        description: _description.text,
        recurring: _recurring,
        eventDatetime: event,
        recurrenceDay: _day,
        startTime: _start == null ? null : _hms(_start!),
        endTime: _end == null ? null : _hms(_end!),
        locationOverride: _place.text,
      );
      navigator.pop(true);
      messenger.showSnackBar(SnackBar(content: Text(l10n.openMatCreated)));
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
        title: Text(l10n.openMatFormTitle),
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
                controller: _description,
                maxLength: 2000,
                maxLines: 3,
                decoration: InputDecoration(labelText: l10n.gymDescriptionLabel, alignLabelWithHint: true),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _recurring,
                onChanged: (v) => setState(() => _recurring = v),
                title: Text(l10n.openMatRecurringLabel),
              ),
              if (_recurring) ...[
                DropdownButtonFormField<String>(
                  initialValue: _day,
                  decoration: InputDecoration(labelText: l10n.openMatDayLabel, prefixIcon: const Icon(Icons.event_repeat)),
                  items: [for (final d in _days) DropdownMenuItem(value: d, child: Text(weekdayLabel(l10n, d)))],
                  onChanged: (v) => setState(() => _day = v ?? _day),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final t = await _pickTime(_start);
                          if (t != null) setState(() => _start = t);
                        },
                        icon: const Icon(Icons.schedule, size: 18),
                        label: Text(_start == null ? l10n.openMatStartLabel : formatTime(context, _start!)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final t = await _pickTime(_end ?? _start);
                          if (t != null) setState(() => _end = t);
                        },
                        icon: const Icon(Icons.schedule, size: 18),
                        label: Text(_end == null ? l10n.openMatEndLabel : formatTime(context, _end!)),
                      ),
                    ),
                  ],
                ),
              ] else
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
                          final t = await _pickTime(_time);
                          if (t != null) setState(() => _time = t);
                        },
                        icon: const Icon(Icons.schedule, size: 18),
                        label: Text(_time == null ? l10n.sparringPickTime : formatTime(context, _time!)),
                      ),
                    ),
                  ],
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
              Text(l10n.placeOverrideHint, style: theme.textTheme.bodySmall),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                child: _saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(l10n.openMatCreateAction, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.6)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
