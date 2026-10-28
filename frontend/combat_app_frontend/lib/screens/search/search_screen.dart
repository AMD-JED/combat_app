import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../models/athlete_result_model.dart';
import '../../models/group_session_model.dart';
import '../../models/gym_model.dart';
import '../../models/open_mat_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/search_provider.dart';
import '../../providers/sports_provider.dart';
import '../sparring/sparring_request_sheet.dart';
import 'widgets/directory_cards.dart';
import 'widgets/search_helpers.dart';

/// Discover tab — Flutter port of the prototype's `SearchScreen.tsx`:
/// one search box, a sport filter and four categories (group sessions,
/// open mats, gyms, athletes). Gym photos/ratings/distance and the radar
/// map of the prototype have no backend data and are left out.
class SearchScreen extends ConsumerStatefulWidget {
  /// The tabs live in an IndexedStack, so the shell tells this screen when it
  /// is really on screen: the lists load on first view, not at app start.
  final bool isActive;
  const SearchScreen({super.key, this.isActive = true});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  static const int _previewCount = 3;

  final _controller = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) _ensureLoaded();
  }

  @override
  void didUpdateWidget(covariant SearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) _ensureLoaded();
  }

  void _ensureLoaded() {
    Future.microtask(() => ref.read(searchProvider.notifier).ensureLoaded());
  }

  @override
  void dispose() {
    _controller.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  SearchNotifier get _notifier => ref.read(searchProvider.notifier);

  void _onChanged(String value) {
    setState(() {}); // refreshes the clear button
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _notifier.setQuery(value));
  }

  void _clear() {
    _controller.clear();
    _debounce?.cancel();
    setState(() {});
    _notifier.setQuery('');
  }

  Future<void> _toggleRsvp(OpenMatModel openMat) async {
    final l10n = AppLocalizations.of(context)!;
    final wasGoing = openMat.isRsvpedByMe;
    try {
      await _notifier.toggleRsvp(openMat);
      if (mounted) showMessage(context, wasGoing ? l10n.openMatRsvpCancelled : l10n.openMatRsvpOk);
    } catch (e) {
      if (mounted) showMessage(context, e.toString());
    }
  }

  Future<void> _toggleEnrollment(GroupSessionModel session) async {
    final l10n = AppLocalizations.of(context)!;
    final wasEnrolled = session.isEnrolledByMe;
    try {
      await _notifier.toggleEnrollment(session);
      if (mounted) showMessage(context, wasEnrolled ? l10n.sessionLeftSnack : l10n.sessionJoinedSnack);
    } catch (e) {
      // The list may be stale (someone took the last spot): reload it.
      if (!mounted) return;
      final full = e.toString().toLowerCase().contains('full');
      showMessage(context, full ? l10n.sessionFullSnack : e.toString());
      if (full) _notifier.load();
    }
  }

  Future<void> _openGym(int gymId) async {
    await context.push('/gyms/$gymId');
    // Membership / RSVPs may have changed on the detail screen.
    if (mounted) _notifier.load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final state = ref.watch(searchProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _controller,
                onChanged: _onChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: l10n.searchHint,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _controller.text.isEmpty
                      ? null
                      : IconButton(icon: const Icon(Icons.close), onPressed: _clear),
                ),
              ),
            ),
            _SportFilter(
              selected: state.sportSlug,
              onSelected: _notifier.setSport,
            ),
            _CategoryTabs(
              selected: state.category,
              onSelected: (c) => _notifier.setCategory(c),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _notifier.load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: _buildSections(context, l10n, theme, state),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildSections(BuildContext context, AppLocalizations l10n, ThemeData theme, SearchState state) {
    final all = state.category == SearchCategory.all;
    final myId = ref.watch(authProvider).user?.id;
    final widgets = <Widget>[];

    List<T> shown<T>(List<T> items) => all ? items.take(_previewCount).toList() : items;
    Widget gap() => const SizedBox(height: 10);

    Widget section<T>({
      required SearchCategory category,
      required String title,
      required Color color,
      required SearchSection<T> data,
      required String emptyText,
      required Widget Function(T item) card,
      Widget? extraNote,
    }) {
      final items = shown(data.items);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: title,
            color: color,
            actionLabel: all && data.items.length > _previewCount ? l10n.searchSeeAll : null,
            onAction: () => _notifier.setCategory(category),
          ),
          if (data.loading && data.items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (data.error != null)
            ErrorNote(message: data.error!, onRetry: _notifier.load)
          else if (items.isEmpty)
            (extraNote ?? EmptyNote(emptyText))
          else
            for (final item in items) ...[card(item), gap()],
          const SizedBox(height: 6),
        ],
      );
    }

    if (all || state.category == SearchCategory.sessions) {
      widgets.add(section<GroupSessionModel>(
        category: SearchCategory.sessions,
        title: l10n.searchSectionSessions,
        color: theme.colorScheme.primary,
        data: state.sessions,
        emptyText: l10n.searchEmptySessions,
        card: (s) => SessionCard(
          session: s,
          onToggle: () => _toggleEnrollment(s),
          onOpenGym: () => _openGym(s.gymId),
        ),
      ));
    }
    if (all || state.category == SearchCategory.openMats) {
      widgets.add(section<OpenMatModel>(
        category: SearchCategory.openMats,
        title: l10n.searchSectionOpenMats,
        color: const Color(0xFF06B6D4),
        data: state.openMats,
        emptyText: l10n.searchEmptyOpenMats,
        card: (m) => OpenMatCard(
          openMat: m,
          onToggle: () => _toggleRsvp(m),
          onOpenGym: () => _openGym(m.gymId),
        ),
      ));
    }
    if (all || state.category == SearchCategory.gyms) {
      widgets.add(section<GymModel>(
        category: SearchCategory.gyms,
        title: l10n.searchSectionGyms,
        color: const Color(0xFF6366F1),
        data: state.gyms,
        emptyText: l10n.searchEmptyGyms,
        card: (g) => GymCard(gym: g, onTap: () => _openGym(g.id)),
      ));
    }
    if (all || state.category == SearchCategory.athletes) {
      widgets.add(section<AthleteResult>(
        category: SearchCategory.athletes,
        title: state.showsSuggestions ? l10n.searchSectionSuggestions : l10n.searchSectionAthletes,
        color: const Color(0xFF10B981),
        data: state.athletes,
        emptyText: l10n.searchEmptyAthletes,
        extraNote: state.athletesNeedCombatProfile ? EmptyNote(l10n.searchNeedCombatProfile) : null,
        card: (a) => AthleteCard(
          result: a,
          isMe: a.user.id == myId,
          onOpenProfile: () => context.push('/u/${a.user.username}'),
          onChallenge: () => showSparringRequestSheet(context, a.user),
          onMessage: () => openChatWith(context, a.user),
        ),
      ));
    }
    return widgets;
  }
}

/// Horizontal "All sports / Combat / Football / Running…" chips.
class _SportFilter extends ConsumerWidget {
  final String? selected;
  final ValueChanged<String?> onSelected;

  const _SportFilter({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final sports = ref.watch(sportsListProvider).valueOrNull ?? const [];

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              label: Text(l10n.searchSportAll),
              selected: selected == null,
              onSelected: (_) => onSelected(null),
            ),
          ),
          for (final sport in sports.where((s) => s.isActive))
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                label: Text(sportNameFor(l10n, sport.slug)),
                selected: selected == sport.slug,
                onSelected: (_) => onSelected(selected == sport.slug ? null : sport.slug),
              ),
            ),
        ],
      ),
    );
  }
}

/// The prototype's four big category tiles; tapping the active one goes back
/// to "all".
class _CategoryTabs extends StatelessWidget {
  final SearchCategory selected;
  final ValueChanged<SearchCategory> onSelected;

  const _CategoryTabs({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final items = <(SearchCategory, IconData, String)>[
      (SearchCategory.gyms, Icons.fitness_center, l10n.searchCategoryGyms),
      (SearchCategory.sessions, Icons.sports_mma, l10n.searchCategorySessions),
      (SearchCategory.openMats, Icons.shield_outlined, l10n.searchCategoryOpenMats),
      (SearchCategory.athletes, Icons.groups_outlined, l10n.searchCategoryAthletes),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          for (final (category, icon, label) in items)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: _CategoryTile(
                  icon: icon,
                  label: label,
                  active: selected == category,
                  onTap: () => onSelected(selected == category ? SearchCategory.all : category),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _CategoryTile({required this.icon, required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final fg = active ? Colors.white : theme.colorScheme.onSurface;

    return Material(
      color: active ? primary : (theme.cardTheme.color ?? theme.colorScheme.surface),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: active ? primary : theme.dividerColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
          child: Column(
            children: [
              Icon(icon, size: 20, color: fg),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
