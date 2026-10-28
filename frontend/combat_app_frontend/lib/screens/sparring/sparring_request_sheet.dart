import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import '../../l10n/app_localizations.dart';
import '../../models/gym_model.dart';
import '../../models/user_model.dart';
import '../../providers/sparring_provider.dart';
import '../../services/gym_service.dart';
import '../../services/sparring_service.dart';
import '../feed/widgets/feed_helpers.dart';
import '../search/widgets/search_helpers.dart';

/// Opens the "challenge [recipient]" sheet. Resolves to true when a request
/// was sent.
Future<bool> showSparringRequestSheet(BuildContext context, UserModel recipient) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => SparringRequestSheet(recipient: recipient),
  );
  return sent ?? false;
}

class SparringRequestSheet extends ConsumerStatefulWidget {
  final UserModel recipient;
  const SparringRequestSheet({super.key, required this.recipient});

  @override
  ConsumerState<SparringRequestSheet> createState() => _SparringRequestSheetState();
}

class _SparringRequestSheetState extends ConsumerState<SparringRequestSheet> {
  final _locationController = TextEditingController();
  final _messageController = TextEditingController();
  List<GymModel> _gyms = const [];
  int? _gymId;
  DateTime? _date;
  TimeOfDay? _time;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _loadGyms();
  }

  @override
  void dispose() {
    _locationController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadGyms() async {
    try {
      final gyms = await GymService().list(limit: 50);
      if (mounted) setState(() => _gyms = gyms);
    } catch (_) {
      // The gym picker is optional — free-text place still works.
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 18, minute: 0),
    );
    if (picked != null) setState(() => _time = picked);
  }

  DateTime? get _scheduledAt {
    final d = _date;
    if (d == null) return null;
    final t = _time ?? const TimeOfDay(hour: 18, minute: 0);
    return DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context)!;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    try {
      await SparringService().createRequest(
        recipientId: widget.recipient.id,
        message: _messageController.text.trim(),
        scheduledAt: _scheduledAt,
        location: _locationController.text.trim(),
        gymId: _gymId,
      );
      // Refresh the outbox so the new request shows up right away.
      Future.microtask(() => ref.read(sparringInboxProvider.notifier).load());
      navigator.pop(true);
      messenger.showSnackBar(SnackBar(content: Text(l10n.sparringSent)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      showMessage(context, e is ApiException ? e.message : e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurfaceVariant;
    final user = widget.recipient;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                RoundedAvatar(url: user.avatarUrl, accent: accent, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.sparringChallengeTitle(user.fullName),
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      Text('@${user.username}', style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<int?>(
              value: _gymId,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.sparringGymLabel, prefixIcon: const Icon(Icons.fitness_center)),
              items: [
                DropdownMenuItem<int?>(value: null, child: Text(l10n.sparringNoGym)),
                for (final g in _gyms)
                  DropdownMenuItem<int?>(value: g.id, child: Text(g.name, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _gymId = v),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _locationController,
              maxLength: 200,
              decoration: InputDecoration(
                labelText: l10n.sparringPlaceLabel,
                prefixIcon: const Icon(Icons.place_outlined),
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event, size: 18),
                    label: Text(
                      _date == null ? l10n.sparringPickDate : MaterialLocalizations.of(context).formatMediumDate(_date!),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.schedule, size: 18),
                    label: Text(_time == null ? l10n.sparringPickTime : formatTime(context, _time!)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _messageController,
              maxLength: 500,
              maxLines: 3,
              decoration: InputDecoration(labelText: l10n.sparringMessageLabel, alignLabelWithHint: true),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _sending ? null : _send,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              child: _sending
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l10n.sparringSend, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.6)),
            ),
          ],
        ),
      ),
    );
  }
}
