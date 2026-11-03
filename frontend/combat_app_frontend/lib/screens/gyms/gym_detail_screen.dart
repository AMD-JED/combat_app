import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../models/group_session_model.dart';
import '../../models/gym_model.dart';
import '../../models/open_mat_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/group_session_service.dart';
import '../../services/gym_service.dart';
import '../../services/open_mat_service.dart';
import '../feed/widgets/feed_helpers.dart';
import '../search/widgets/directory_cards.dart';
import '../search/widgets/search_helpers.dart';

/// Gym sheet — Flutter port of the prototype's `GymModal.tsx`, as a full
/// screen: details, join/leave, directions, plus the gym's upcoming group
/// sessions and open mats (which the prototype only hinted at in one line).
class GymDetailScreen extends ConsumerStatefulWidget {
  final int gymId;
  const GymDetailScreen({super.key, required this.gymId});

  @override
  ConsumerState<GymDetailScreen> createState() => _GymDetailScreenState();
}

class _GymDetailScreenState extends ConsumerState<GymDetailScreen> {
  final _gymService = GymService();
  final _sessionService = GroupSessionService();
  final _openMatService = OpenMatService();

  GymModel? _gym;
  List<GroupSessionModel> _sessions = [];
  List<OpenMatModel> _openMats = [];
  bool _loading = true;
  String? _error;
  bool _membershipBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _gym == null;
      _error = null;
    });
    try {
      final gymFuture = _gymService.getById(widget.gymId);
      final sessionsFuture = _gymService.sessions(widget.gymId);
      final openMatsFuture = _gymService.openMats(widget.gymId);
      final gym = await gymFuture;
      final sessions = await sessionsFuture;
      final openMats = await openMatsFuture;
      if (!mounted) return;
      setState(() {
        _gym = gym;
        _sessions = sessions;
        _openMats = openMats;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _toggleMembership() async {
    final gym = _gym;
    if (gym == null || _membershipBusy) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() => _membershipBusy = true);
    try {
      if (gym.isMember) {
        await _gymService.leave(gym.id);
      } else {
        await _gymService.join(gym.id);
      }
      final refreshed = await _gymService.getById(gym.id);
      if (!mounted) return;
      setState(() => _gym = refreshed);
      showMessage(context, gym.isMember ? l10n.gymLeftSnack(gym.name) : l10n.gymJoinedSnack(gym.name));
    } catch (e) {
      if (mounted) showMessage(context, e.toString());
    } finally {
      if (mounted) setState(() => _membershipBusy = false);
    }
  }

  Future<void> _toggleSession(GroupSessionModel session) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final updated = await _sessionService.setEnrolled(session, enrolled: !session.isEnrolledByMe);
      if (!mounted) return;
      setState(() => _sessions = [for (final s in _sessions) s.id == updated.id ? updated : s]);
      showMessage(context, session.isEnrolledByMe ? l10n.sessionLeftSnack : l10n.sessionJoinedSnack);
    } catch (e) {
      if (!mounted) return;
      final full = e.toString().toLowerCase().contains('full');
      showMessage(context, full ? l10n.sessionFullSnack : e.toString());
      if (full) _load();
    }
  }

  Future<void> _toggleOpenMat(OpenMatModel openMat) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final updated = await _openMatService.setRsvp(openMat, going: !openMat.isRsvpedByMe);
      if (!mounted) return;
      setState(() => _openMats = [for (final m in _openMats) m.id == updated.id ? updated : m]);
      showMessage(context, openMat.isRsvpedByMe ? l10n.openMatRsvpCancelled : l10n.openMatRsvpOk);
    } catch (e) {
      if (mounted) showMessage(context, e.toString());
    }
  }

  /// Opens a management form and reloads the page when something changed.
  Future<void> _manage(String location, {Object? extra}) async {
    final changed = await context.push<bool>(location, extra: extra);
    if (changed == true) _load();
  }

  Future<bool> _confirm(String title, String body) async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancelButton)),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.deleteButton)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _deleteSession(GroupSessionModel session) async {
    final l10n = AppLocalizations.of(context)!;
    if (!await _confirm(l10n.sessionDeleteTitle, l10n.sessionDeleteBody)) return;
    try {
      await _sessionService.delete(session.id);
      if (mounted) setState(() => _sessions = _sessions.where((s) => s.id != session.id).toList());
    } catch (e) {
      if (mounted) showMessage(context, e.toString());
    }
  }

  Future<void> _deleteOpenMat(OpenMatModel openMat) async {
    final l10n = AppLocalizations.of(context)!;
    if (!await _confirm(l10n.openMatDeleteTitle, l10n.openMatDeleteBody)) return;
    try {
      await _openMatService.delete(openMat.id);
      if (mounted) setState(() => _openMats = _openMats.where((m) => m.id != openMat.id).toList());
    } catch (e) {
      if (mounted) showMessage(context, e.toString());
    }
  }

  Future<void> _openDirections(GymModel gym) async {
    final query = [gym.name, if (gym.location != null) gym.location!].join(' ');
    final uri = Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': query});
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _call(String phone) async {
    await launchUrl(Uri(scheme: 'tel', path: phone));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final gym = _gym;

    return Scaffold(
      appBar: AppBar(title: Text(gym?.name ?? '')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : gym == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(l10n.gymLoadFailed, style: Theme.of(context).textTheme.bodyMedium),
                        if (_error != null) ...[
                          const SizedBox(height: 6),
                          Text(_error!, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                        ],
                        const SizedBox(height: 10),
                        TextButton(onPressed: _load, child: Text(l10n.searchRetry)),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(onRefresh: _load, child: _buildContent(context, l10n, gym)),
    );
  }

  Widget _buildContent(BuildContext context, AppLocalizations l10n, GymModel gym) {
    final theme = Theme.of(context);
    final myId = ref.watch(authProvider).user?.id;
    final isOwner = gym.owner != null && gym.owner!.id == myId;
    final accent = accentForSport(gym.sports.isEmpty ? null : gym.sports.first);
    final phone = gym.contactPhone;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        // Banner
        Container(
          height: 130,
          decoration: BoxDecoration(
            gradient: accentGradient(accent.color),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Stack(
            children: [
              PositionedDirectional(
                end: 18,
                top: 14,
                child: Icon(accent.icon, size: 92, color: Colors.white.withValues(alpha: 0.2)),
              ),
              PositionedDirectional(
                start: 18,
                end: 18,
                bottom: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      gym.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                    if (gym.location != null && gym.location!.isNotEmpty)
                      Row(
                        children: [
                          const Icon(Icons.place_outlined, size: 15, color: Colors.white70),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              gym.location!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            InfoLine(icon: Icons.groups_outlined, text: l10n.gymMembers(gym.memberCount)),
            if (isOwner)
              TagChip(l10n.gymOwnerBadge, color: theme.colorScheme.primary)
            else if (gym.isMember)
              TagChip(l10n.gymMemberBadge, color: const Color(0xFF10B981)),
          ],
        ),
        const SizedBox(height: 14),
        // Actions
        Row(
          children: [
            if (!isOwner)
              Expanded(
                child: gym.isMember
                    ? OutlinedButton(
                        onPressed: _membershipBusy ? null : _toggleMembership,
                        child: Text(l10n.gymLeave),
                      )
                    : FilledButton(
                        onPressed: _membershipBusy ? null : _toggleMembership,
                        child: Text(l10n.gymJoin),
                      ),
              ),
            if (!isOwner) const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _openDirections(gym),
                icon: const Icon(Icons.navigation_outlined, size: 18),
                label: Text(l10n.gymDirections),
              ),
            ),
            if (phone != null && phone.isNotEmpty) ...[
              const SizedBox(width: 10),
              IconButton.outlined(
                tooltip: l10n.gymCall,
                onPressed: () => _call(phone),
                icon: const Icon(Icons.call_outlined),
              ),
            ],
          ],
        ),
        if (isOwner) ...[
          const SizedBox(height: 14),
          CardShell(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.gymManageTitle, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _manage('/gyms/${gym.id}/edit', extra: gym),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(l10n.gymEditAction),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _manage('/gyms/${gym.id}/open-mats/new'),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(l10n.gymAddOpenMat),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _manage('/gyms/${gym.id}/sessions/new', extra: gym.sports),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(l10n.gymAddSession),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        if (gym.description != null && gym.description!.isNotEmpty) ...[
          const SizedBox(height: 18),
          _Heading(l10n.gymAbout),
          Text(gym.description!, style: theme.textTheme.bodyMedium?.copyWith(fontSize: 14.5)),
        ],
        if (gym.sports.isNotEmpty) ...[
          const SizedBox(height: 18),
          _Heading(l10n.gymDisciplines),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in gym.sports) TagChip(sportNameFor(l10n, s), color: accentForSport(s).color),
            ],
          ),
        ],
        if (gym.owner != null) ...[
          const SizedBox(height: 18),
          _Heading(l10n.gymHeadCoach),
          CardShell(
            onTap: () => context.push('/u/${gym.owner!.username}'),
            child: Row(
              children: [
                RoundedAvatar(url: gym.owner!.avatarUrl, accent: theme.colorScheme.primary, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        gym.owner!.fullName,
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text('@${gym.owner!.username}', style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),
        _Heading(l10n.gymUpcomingSessions),
        if (_sessions.isEmpty)
          EmptyNote(l10n.gymNothingScheduled)
        else
          for (final s in _sessions) ...[
            SessionCard(session: s, onToggle: () => _toggleSession(s)),
            if (isOwner) _OwnerDelete(label: l10n.manageDelete, onTap: () => _deleteSession(s)),
            const SizedBox(height: 10),
          ],
        const SizedBox(height: 12),
        _Heading(l10n.gymOpenMats),
        if (_openMats.isEmpty)
          EmptyNote(l10n.gymNothingScheduled)
        else
          for (final m in _openMats) ...[
            OpenMatCard(openMat: m, onToggle: () => _toggleOpenMat(m)),
            if (isOwner) _OwnerDelete(label: l10n.manageDelete, onTap: () => _deleteOpenMat(m)),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800, fontSize: 16),
      ),
    );
  }
}


/// Small "Delete" link under a session / open mat card, owner only.
class _OwnerDelete extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _OwnerDelete({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: TextButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.delete_outline, size: 18),
        label: Text(label),
        style: TextButton.styleFrom(foregroundColor: const Color(0xFFEF4444)),
      ),
    );
  }
}
