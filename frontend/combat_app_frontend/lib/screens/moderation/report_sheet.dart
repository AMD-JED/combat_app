import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/error_text.dart';
import '../../l10n/app_localizations.dart';
import '../../models/user_model.dart';
import '../../providers/conversations_provider.dart';
import '../../providers/post_provider.dart';
import '../../providers/reels_provider.dart';
import '../../services/moderation_service.dart';
import '../search/widgets/search_helpers.dart' show showMessage;

const _reasons = ['spam', 'harassment', 'inappropriate', 'fake', 'other'];

String reportReasonLabel(AppLocalizations l10n, String reason) {
  switch (reason) {
    case 'spam':
      return l10n.reportReasonSpam;
    case 'harassment':
      return l10n.reportReasonHarassment;
    case 'inappropriate':
      return l10n.reportReasonInappropriate;
    case 'fake':
      return l10n.reportReasonFake;
    default:
      return l10n.reportReasonOther;
  }
}

/// [targetType]: user | post | reel | comment.
Future<void> showReportSheet(
  BuildContext context, {
  required String targetType,
  required int targetId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ReportSheet(targetType: targetType, targetId: targetId),
  );
}

class _ReportSheet extends StatefulWidget {
  final String targetType;
  final int targetId;
  const _ReportSheet({required this.targetType, required this.targetId});

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  String _reason = 'spam';
  final _details = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context)!;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    try {
      await ModerationService().report(
        targetType: widget.targetType,
        targetId: widget.targetId,
        reason: _reason,
        details: _details.text,
      );
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(l10n.reportSent)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      showMessage(context, friendlyError(l10n, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.reportTitle, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            RadioGroup<String>(
              groupValue: _reason,
              onChanged: (v) => setState(() => _reason = v ?? _reason),
              child: Column(
                children: [
                  for (final r in _reasons)
                    RadioListTile<String>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(reportReasonLabel(l10n, r)),
                      value: r,
                    ),
                ],
              ),
            ),
            TextField(
              controller: _details,
              maxLines: 3,
              maxLength: 1000,
              decoration: InputDecoration(hintText: l10n.reportDetailsHint),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _sending ? null : _send,
                child: _sending
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(l10n.reportSend),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for confirmation, blocks [user], and refreshes what the block changes
/// (feed, reels, conversations). Returns true when the block went through.
Future<bool> confirmAndBlock(BuildContext context, WidgetRef ref, UserModel user) async {
  final l10n = AppLocalizations.of(context)!;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.blockConfirmTitle(user.username)),
      content: Text(l10n.blockConfirmBody),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancelButton)),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.blockUserAction)),
      ],
    ),
  );
  if (ok != true) return false;
  try {
    await ModerationService().block(user.id);
  } catch (e) {
    if (context.mounted) showMessage(context, friendlyError(l10n, e));
    return false;
  }
  ref.read(feedProvider.notifier).fetchFeed();
  ref.read(reelsProvider.notifier).fetch();
  ref.read(conversationsProvider.notifier).fetchConversations();
  if (context.mounted) showMessage(context, l10n.blockedDone(user.username));
  return true;
}
