import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/athlete_result_model.dart';
import '../../../models/group_session_model.dart';
import '../../../models/gym_model.dart';
import '../../../models/open_mat_model.dart';
import '../../feed/widgets/feed_helpers.dart';
import 'search_helpers.dart';

/// Rounded, bordered surface shared by every directory card.
class CardShell extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  const CardShell({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(14)});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.cardTheme.color ?? theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: theme.dividerColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Section title with a coloured dot (like the prototype) and optional
/// trailing action ("See all").
class SectionHeader extends StatelessWidget {
  final String title;
  final Color color;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({super.key, required this.title, required this.color, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          if (actionLabel != null)
            GestureDetector(
              onTap: onAction,
              child: Text(
                actionLabel!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class EmptyNote extends StatelessWidget {
  final String text;
  const EmptyNote(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CardShell(
      padding: const EdgeInsets.all(22),
      child: SizedBox(
        width: double.infinity,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class ErrorNote extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorNote({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return CardShell(
      padding: const EdgeInsets.all(18),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            Text(l10n.searchLoadFailed, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(message, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            TextButton(onPressed: onRetry, child: Text(l10n.searchRetry)),
          ],
        ),
      ),
    );
  }
}

/// Small pill button that shows a spinner while its async action runs and
/// ignores taps meanwhile (join / RSVP).
class ActionPill extends StatefulWidget {
  final String label;
  final IconData? icon;
  final Color color;
  final bool filled;
  final Future<void> Function()? onPressed; // null = disabled

  const ActionPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.filled = true,
    this.onPressed,
  });

  @override
  State<ActionPill> createState() => _ActionPillState();
}

class _ActionPillState extends State<ActionPill> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy || widget.onPressed == null) return;
    setState(() => _busy = true);
    try {
      await widget.onPressed!();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null;
    final fg = widget.filled ? Colors.white : widget.color;
    final bg = widget.filled ? widget.color : widget.color.withValues(alpha: 0.12);

    return Opacity(
      opacity: disabled ? 0.45 : 1,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: disabled ? null : _run,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_busy)
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                  )
                else if (widget.icon != null)
                  Icon(widget.icon, size: 15, color: fg),
                if (_busy || widget.icon != null) const SizedBox(width: 5),
                Text(
                  widget.label,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: fg),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small tinted label ("Intense", "Boxing", "Member"…).
class TagChip extends StatelessWidget {
  final String text;
  final Color? color;
  const TagChip(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = color ?? theme.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: base.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: base)),
    );
  }
}

class InfoLine extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? iconColor;
  const InfoLine({super.key, required this.icon, required this.text, this.iconColor});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: iconColor ?? theme.colorScheme.primary),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 12.5),
          ),
        ),
      ],
    );
  }
}

/// Group training session (prototype's "Séances & entraînements collectifs").
class SessionCard extends StatelessWidget {
  final GroupSessionModel session;
  final Future<void> Function() onToggle;
  final VoidCallback? onOpenGym;

  const SessionCard({super.key, required this.session, required this.onToggle, this.onOpenGym});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final price = formatPrice(l10n, session.priceCents, session.currency);
    final intensity = intensityColor(session.intensity);

    final String actionLabel;
    final Color actionColor;
    final bool filled;
    final IconData? icon;
    final bool enabled;
    if (session.isEnrolledByMe) {
      actionLabel = l10n.sessionJoined;
      actionColor = const Color(0xFF10B981);
      filled = true;
      icon = Icons.check;
      enabled = true;
    } else if (session.isFull) {
      actionLabel = l10n.sessionFull;
      actionColor = theme.colorScheme.onSurfaceVariant;
      filled = false;
      icon = null;
      enabled = false;
    } else {
      actionLabel = l10n.sessionJoin;
      actionColor = theme.colorScheme.primary;
      filled = true;
      icon = null;
      enabled = true;
    }

    return CardShell(
      onTap: onOpenGym,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TagChip(intensityLabel(l10n, session.intensity), color: intensity),
              if (session.category != null && session.category!.isNotEmpty) ...[
                const SizedBox(width: 6),
                Flexible(child: TagChip(session.category!)),
              ],
              const Spacer(),
              if (price != null) TagChip(price, color: const Color(0xFF10B981)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            session.title,
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800, fontSize: 15.5),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              InfoLine(icon: Icons.schedule, text: formatDateTime(context, session.startsAt)),
              InfoLine(
                icon: Icons.timer_outlined,
                text: l10n.sessionDuration(session.durationMinutes),
                iconColor: const Color(0xFFF59E0B),
              ),
              InfoLine(icon: Icons.place_outlined, text: session.gymName),
              InfoLine(
                icon: Icons.groups_outlined,
                text: l10n.sessionSlotsLeft(session.slotsLeft),
                iconColor: const Color(0xFF6366F1),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(height: 1, color: theme.dividerColor),
          const SizedBox(height: 10),
          Row(
            children: [
              if (session.coachName != null) ...[
                RoundedAvatar(url: session.coachAvatarUrl, accent: theme.colorScheme.primary, size: 30),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.coachName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      Text(l10n.sessionCoach, style: theme.textTheme.bodySmall?.copyWith(fontSize: 11)),
                    ],
                  ),
                ),
              ] else
                const Spacer(),
              ActionPill(
                label: actionLabel,
                icon: icon,
                color: actionColor,
                filled: filled,
                onPressed: enabled ? onToggle : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Open mat / free slot (prototype's "Open Mats & créneaux libres").
class OpenMatCard extends StatelessWidget {
  final OpenMatModel openMat;
  final Future<void> Function() onToggle;
  final VoidCallback? onOpenGym;

  const OpenMatCard({super.key, required this.openMat, required this.onToggle, this.onOpenGym});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    const cyan = Color(0xFF06B6D4);
    final going = openMat.isRsvpedByMe;

    return CardShell(
      onTap: onOpenGym,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            openMat.title,
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800, fontSize: 15.5),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              InfoLine(
                icon: openMat.isRecurring ? Icons.repeat : Icons.event,
                text: openMatWhen(context, l10n, openMat),
                iconColor: cyan,
              ),
              InfoLine(
                icon: Icons.place_outlined,
                text: [openMat.gymName, if (openMat.location != null) openMat.location!].join(' • '),
              ),
            ],
          ),
          if (openMat.description != null && openMat.description!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              openMat.description!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 10),
          Divider(height: 1, color: theme.dividerColor),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ActionPill(
              label: going ? l10n.openMatGoing(openMat.rsvpCount) : l10n.openMatParticipate(openMat.rsvpCount),
              icon: going ? Icons.check_circle_outline : null,
              color: cyan,
              filled: going,
              onPressed: onToggle,
            ),
          ),
        ],
      ),
    );
  }
}

/// Gym / academy (prototype's "Académies & Clubs"). The prototype's photo,
/// rating and distance have no backend data, so the banner is a sport-tinted
/// gradient instead.
class GymCard extends StatelessWidget {
  final GymModel gym;
  final VoidCallback onTap;

  const GymCard({super.key, required this.gym, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final accent = accentForSport(gym.sports.isEmpty ? null : gym.sports.first);

    return CardShell(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 84,
            width: double.infinity,
            decoration: BoxDecoration(gradient: accentGradient(accent.color)),
            child: Stack(
              children: [
                PositionedDirectional(
                  end: 14,
                  top: 10,
                  child: Icon(accent.icon, size: 64, color: Colors.white.withValues(alpha: 0.22)),
                ),
                PositionedDirectional(
                  start: 14,
                  end: 14,
                  bottom: 10,
                  child: Text(
                    gym.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (gym.location != null && gym.location!.isNotEmpty)
                  InfoLine(icon: Icons.place_outlined, text: gym.location!),
                if (gym.sports.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final s in gym.sports) TagChip(sportNameFor(l10n, s), color: accentForSport(s).color),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.groups_outlined, size: 15, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 5),
                    Text(l10n.gymMembers(gym.memberCount), style: theme.textTheme.bodySmall),
                    if (gym.isMember) ...[
                      const SizedBox(width: 8),
                      TagChip(l10n.gymMemberBadge, color: const Color(0xFF10B981)),
                    ],
                    const Spacer(),
                    Text(
                      l10n.gymViewDetails,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 18, color: theme.colorScheme.primary),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Athlete / sparring partner (prototype's "Athlètes & Partenaires").
class AthleteCard extends StatelessWidget {
  final AthleteResult result;
  final bool isMe;
  final VoidCallback onOpenProfile;
  final VoidCallback onChallenge;
  final VoidCallback onMessage;

  const AthleteCard({
    super.key,
    required this.result,
    required this.isMe,
    required this.onOpenProfile,
    required this.onChallenge,
    required this.onMessage,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final user = result.user;

    final details = <String>[
      if (user.beltRank != null && user.beltRank!.isNotEmpty) user.beltRank!,
      if (user.weightClass != null) user.weightClass!.value,
    ];
    final secondary = <String>[
      if (user.gymAffiliation != null && user.gymAffiliation!.isNotEmpty) user.gymAffiliation!,
      if (user.location != null && user.location!.isNotEmpty) user.location!,
    ];

    return CardShell(
      onTap: onOpenProfile,
      child: Row(
        children: [
          RoundedAvatar(url: user.avatarUrl, accent: scheme.primary, size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800, fontSize: 14.5),
                      ),
                    ),
                    if (result.matchScore != null) ...[
                      const SizedBox(width: 6),
                      TagChip(l10n.athleteMatch(result.matchScore!), color: scheme.primary),
                    ],
                  ],
                ),
                Text('@${user.username}', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                if (details.isNotEmpty)
                  Text(
                    details.join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w600),
                  ),
                if (secondary.isNotEmpty)
                  Text(
                    secondary.join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
                  ),
              ],
            ),
          ),
          if (!isMe) ...[
            const SizedBox(width: 8),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _SquareIconButton(
                  icon: Icons.sports_mma,
                  tooltip: l10n.athleteChallenge,
                  color: scheme.primary,
                  onTap: onChallenge,
                ),
                const SizedBox(height: 6),
                _SquareIconButton(
                  icon: Icons.chat_bubble_outline,
                  tooltip: l10n.athleteMessage,
                  color: scheme.onSurfaceVariant,
                  onTap: onMessage,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SquareIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  const _SquareIconButton({required this.icon, required this.tooltip, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(9), child: Icon(icon, size: 18, color: color)),
        ),
      ),
    );
  }
}
