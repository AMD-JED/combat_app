import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../models/program_model.dart';
import '../../services/program_service.dart';

/// The coach's editor for one day (week + day number + its exercises).
class ProgramDayScreen extends StatefulWidget {
  final int programId;

  /// Null for a new day.
  final int? week;
  final int? day;
  const ProgramDayScreen({super.key, required this.programId, this.week, this.day});

  @override
  State<ProgramDayScreen> createState() => _ProgramDayScreenState();
}

/// Text controllers of one exercise card.
class _Row {
  _Row([ProgramExercise? e])
      : name = TextEditingController(text: e?.name ?? ''),
        sets = TextEditingController(text: e?.sets?.toString() ?? ''),
        reps = TextEditingController(text: e?.reps ?? ''),
        rest = TextEditingController(text: e?.restSeconds?.toString() ?? ''),
        video = TextEditingController(text: e?.videoUrl ?? ''),
        notes = TextEditingController(text: e?.notes ?? '');

  final TextEditingController name, sets, reps, rest, video, notes;

  static String? _text(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  ProgramExercise toExercise() => ProgramExercise(
        name: name.text.trim(),
        sets: int.tryParse(sets.text.trim()),
        reps: _text(reps),
        restSeconds: int.tryParse(rest.text.trim()),
        notes: _text(notes),
        videoUrl: _text(video),
      );

  void dispose() {
    for (final c in [name, sets, reps, rest, video, notes]) {
      c.dispose();
    }
  }
}

class _ProgramDayScreenState extends State<ProgramDayScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _rows = <_Row>[];
  late int _week = widget.week ?? 1;
  late int _day = widget.day ?? 1;
  Program? _program;
  bool _busy = false;

  bool get _isNew => widget.week == null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await ProgramService().get(widget.programId);
      if (!mounted) return;
      if (_isNew) {
        // Suggest the day after the last one.
        if (p.days.isNotEmpty) {
          final last = p.days.last;
          _week = last.day == 7 ? (last.week < 52 ? last.week + 1 : 52) : last.week;
          _day = last.day == 7 ? 1 : last.day + 1;
        }
        _rows.add(_Row());
      } else {
        for (final d in p.days) {
          if (d.week == _week && d.day == _day) {
            _title.text = d.title ?? '';
            _rows.addAll(d.exercises.map(_Row.new));
          }
        }
        if (_rows.isEmpty) _rows.add(_Row());
      }
      setState(() => _program = p);
    } catch (e) {
      if (!mounted) return;
      _snack(e.toString());
      context.pop();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _snack(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context)!;
    // Saving a "new" day over an existing one would silently replace it.
    if (_isNew && _program!.days.any((d) => d.week == _week && d.day == _day)) {
      _snack(l10n.programDayExists);
      return;
    }
    setState(() => _busy = true);
    try {
      await ProgramService().saveDay(widget.programId, _week, _day, _title.text.trim(),
          _rows.map((r) => r.toExercise()).toList());
      if (mounted) context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack(e.toString());
    }
  }

  Widget _number(int value, int max, String label, ValueChanged<int> onChanged) =>
      DropdownButtonFormField<int>(
        initialValue: value,
        decoration: InputDecoration(labelText: label),
        items: [for (var i = 1; i <= max; i++) DropdownMenuItem(value: i, child: Text('$i'))],
        onChanged: _isNew ? (v) => setState(() => onChanged(v!)) : null,
      );

  Widget _field(TextEditingController c, String label,
          {int max = 500, bool number = false, String? Function(String?)? validator}) =>
      TextFormField(
        controller: c,
        maxLength: number ? null : max,
        keyboardType: number ? TextInputType.number : null,
        validator: validator,
        decoration: InputDecoration(labelText: label, counterText: ''),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    String? range(String? v, int min, int max) {
      final t = (v ?? '').trim();
      if (t.isEmpty) return null;
      final n = int.tryParse(t);
      return n == null || n < min || n > max ? '$min–$max' : null;
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.programDayTitle)),
      body: _program == null
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _form,
              // Not a lazy ListView: off-screen fields must still be validated.
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      Expanded(child: _number(_week, 52, l10n.programWeekLabel, (v) => _week = v)),
                      const SizedBox(width: 12),
                      Expanded(child: _number(_day, 7, l10n.programDayLabel, (v) => _day = v)),
                    ]),
                    const SizedBox(height: 8),
                    _field(_title, l10n.programDayNameLabel, max: 150),
                    for (var i = 0; i < _rows.length; i++)
                      Card(
                        key: ObjectKey(_rows[i]),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(children: [
                            Row(children: [
                              Expanded(
                                child: _field(_rows[i].name, l10n.programExerciseLabel,
                                    max: 120,
                                    validator: (v) => (v ?? '').trim().isEmpty
                                        ? l10n.programRequired
                                        : null),
                              ),
                              if (_rows.length > 1)
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  tooltip: l10n.deleteButton,
                                  onPressed: () {
                                    final row = _rows[i];
                                    setState(() => _rows.removeAt(i));
                                    // Dispose once its fields have left the tree.
                                    WidgetsBinding.instance
                                        .addPostFrameCallback((_) => row.dispose());
                                  },
                                ),
                            ]),
                            Row(children: [
                              Expanded(
                                  child: _field(_rows[i].sets, l10n.programSetsLabel,
                                      number: true, validator: (v) => range(v, 1, 100))),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: _field(_rows[i].reps, l10n.programRepsLabel, max: 40)),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: _field(_rows[i].rest, l10n.programRestLabel,
                                      number: true, validator: (v) => range(v, 0, 3600))),
                            ]),
                            _field(_rows[i].video, l10n.programVideoLabel,
                                validator: (v) {
                              final t = (v ?? '').trim().toLowerCase();
                              return t.isEmpty ||
                                      t.startsWith('http://') ||
                                      t.startsWith('https://')
                                  ? null
                                  : 'https://…';
                            }),
                            _field(_rows[i].notes, l10n.programNotesLabel),
                          ]),
                        ),
                      ),
                    if (_rows.length < 30)
                      TextButton.icon(
                        icon: const Icon(Icons.add),
                        label: Text(l10n.programAddExercise),
                        onPressed: () => setState(() => _rows.add(_Row())),
                      ),
                    const SizedBox(height: 8),
                    ElevatedButton(
                        onPressed: _busy ? null : _save, child: Text(l10n.saveButton)),
                  ],
                ),
              ),
            ),
    );
  }
}
