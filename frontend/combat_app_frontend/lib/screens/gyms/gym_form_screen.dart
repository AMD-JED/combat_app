import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../l10n/app_localizations.dart';
import '../../models/gym_model.dart';
import '../../services/gym_service.dart';
import '../search/widgets/search_helpers.dart';

/// Create a gym (the creator becomes its owner) or, with [gym], edit one.
class GymFormScreen extends StatefulWidget {
  final GymModel? gym;
  const GymFormScreen({super.key, this.gym});

  @override
  State<GymFormScreen> createState() => _GymFormScreenState();
}

class _GymFormScreenState extends State<GymFormScreen> {
  static const _sports = ['combat', 'football', 'running'];
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  late final _name = TextEditingController(text: widget.gym?.name ?? '');
  late final _description = TextEditingController(text: widget.gym?.description ?? '');
  late final _location = TextEditingController(text: widget.gym?.location ?? '');
  late final _phone = TextEditingController(text: widget.gym?.contactPhone ?? '');
  late final _email = TextEditingController(text: widget.gym?.contactEmail ?? '');
  late final Set<String> _selected = {...?widget.gym?.sports};
  bool _saving = false;

  bool get _editing => widget.gym != null;

  @override
  void dispose() {
    for (final c in [_name, _description, _location, _phone, _email]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    if (_name.text.trim().length < 2) {
      showMessage(context, l10n.gymNameError);
      return;
    }
    final email = _email.text.trim();
    if (email.isNotEmpty && !_emailPattern.hasMatch(email)) {
      showMessage(context, l10n.gymEmailError);
      return;
    }

    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      final service = GymService();
      final sports = _sports.where(_selected.contains).toList();
      if (_editing) {
        await service.update(
          widget.gym!.id,
          name: _name.text,
          description: _description.text,
          location: _location.text,
          sports: sports,
          phone: _phone.text,
          email: email,
        );
        router.pop(true);
        messenger.showSnackBar(SnackBar(content: Text(l10n.gymSaved)));
      } else {
        final created = await service.create(
          name: _name.text,
          description: _description.text,
          location: _location.text,
          sports: sports,
          phone: _phone.text,
          email: email,
        );
        // Replace the form with the new gym's page.
        router.pushReplacement('/gyms/${created.id}');
        messenger.showSnackBar(SnackBar(content: Text(l10n.gymCreated)));
      }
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
        title: Text(_editing ? l10n.gymEditTitle : l10n.gymCreateTitle),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                maxLength: 150,
                decoration: InputDecoration(labelText: l10n.gymNameLabel, prefixIcon: const Icon(Icons.fitness_center), counterText: ''),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _location,
                maxLength: 200,
                decoration: InputDecoration(labelText: l10n.gymLocationLabel, prefixIcon: const Icon(Icons.place_outlined), counterText: ''),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _description,
                maxLength: 2000,
                maxLines: 4,
                decoration: InputDecoration(labelText: l10n.gymDescriptionLabel, alignLabelWithHint: true),
              ),
              const SizedBox(height: 8),
              Text(l10n.gymSportsLabel, style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final s in _sports)
                    FilterChip(
                      label: Text(sportNameFor(l10n, s)),
                      selected: _selected.contains(s),
                      onSelected: (v) => setState(() => v ? _selected.add(s) : _selected.remove(s)),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _phone,
                maxLength: 30,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: l10n.gymPhoneLabel, prefixIcon: const Icon(Icons.call_outlined), counterText: ''),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: l10n.gymEmailLabel, prefixIcon: const Icon(Icons.mail_outline)),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                child: _saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(_editing ? l10n.gymSaveAction : l10n.gymCreateAction,
                        style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.6)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
