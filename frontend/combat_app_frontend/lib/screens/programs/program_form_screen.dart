import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../services/program_service.dart';

/// Create a program, or edit its title and description ([programId] set).
class ProgramFormScreen extends StatefulWidget {
  final int? programId;
  const ProgramFormScreen({super.key, this.programId});

  @override
  State<ProgramFormScreen> createState() => _ProgramFormScreenState();
}

class _ProgramFormScreenState extends State<ProgramFormScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  bool _busy = false;
  late bool _loading = widget.programId != null;

  @override
  void initState() {
    super.initState();
    if (widget.programId != null) _load();
  }

  Future<void> _load() async {
    try {
      final p = await ProgramService().get(widget.programId!);
      _title.text = p.title;
      _description.text = p.description ?? '';
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      context.pop(); // never save empty fields over an existing program
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final service = ProgramService();
      final title = _title.text.trim();
      final description = _description.text.trim();
      if (widget.programId == null) {
        final p = await service.create(title, description);
        if (mounted) context.pop(p.id); // the list then opens it
      } else {
        await service.update(widget.programId!, title: title, description: description);
        if (mounted) context.pop();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.programId == null ? l10n.programNew : l10n.programEdit)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  TextFormField(
                    controller: _title,
                    maxLength: 150,
                    decoration: InputDecoration(labelText: l10n.programTitleLabel),
                    validator: (v) =>
                        (v ?? '').trim().length < 2 ? l10n.programRequired : null,
                  ),
                  TextFormField(
                    controller: _description,
                    maxLength: 2000,
                    minLines: 3,
                    maxLines: 8,
                    decoration: InputDecoration(labelText: l10n.programDescriptionLabel),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                      onPressed: _busy ? null : _save, child: Text(l10n.saveButton)),
                ],
              ),
            ),
    );
  }
}
