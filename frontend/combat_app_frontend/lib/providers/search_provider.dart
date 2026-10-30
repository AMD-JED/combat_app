import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_exception.dart';
import '../models/athlete_result_model.dart';
import '../models/group_session_model.dart';
import '../models/gym_model.dart';
import '../models/open_mat_model.dart';
import '../services/group_session_service.dart';
import '../services/gym_service.dart';
import '../services/open_mat_service.dart';
import '../services/sparring_service.dart';
import '../services/user_service.dart';
import 'auth_provider.dart';

enum SearchCategory { all, gyms, sessions, openMats, athletes }

/// One independently-loading list of the Search screen, so a failing
/// category never blanks the others.
class SearchSection<T> {
  final List<T> items;
  final bool loading;
  final String? error;

  // Not `const`: a const list literal cannot take the type parameter T.
  SearchSection({List<T>? items, this.loading = false, this.error}) : items = items ?? <T>[];

  SearchSection<T> copyWith({List<T>? items, bool? loading, String? error, bool clearError = false}) {
    return SearchSection<T>(
      items: items ?? this.items,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class SearchState {
  final String query;
  final String? sportSlug; // null = all sports
  final SearchCategory category;
  final bool loadedOnce;
  final SearchSection<GymModel> gyms;
  final SearchSection<GroupSessionModel> sessions;
  final SearchSection<OpenMatModel> openMats;
  final SearchSection<AthleteResult> athletes;

  /// True when the sparring suggestions were refused because the person has
  /// no 'combat' sport profile yet (backend 400) — the UI shows a hint.
  final bool athletesNeedCombatProfile;

  SearchState({
    this.query = '',
    this.sportSlug,
    this.category = SearchCategory.all,
    this.loadedOnce = false,
    SearchSection<GymModel>? gyms,
    SearchSection<GroupSessionModel>? sessions,
    SearchSection<OpenMatModel>? openMats,
    SearchSection<AthleteResult>? athletes,
    this.athletesNeedCombatProfile = false,
  })  : gyms = gyms ?? SearchSection<GymModel>(),
        sessions = sessions ?? SearchSection<GroupSessionModel>(),
        openMats = openMats ?? SearchSection<OpenMatModel>(),
        athletes = athletes ?? SearchSection<AthleteResult>();

  /// With no (or a 1-letter) query the Athletes tab shows suggestions.
  bool get showsSuggestions => query.trim().length < 2;

  SearchState copyWith({
    String? query,
    String? sportSlug,
    bool clearSport = false,
    SearchCategory? category,
    bool? loadedOnce,
    SearchSection<GymModel>? gyms,
    SearchSection<GroupSessionModel>? sessions,
    SearchSection<OpenMatModel>? openMats,
    SearchSection<AthleteResult>? athletes,
    bool? athletesNeedCombatProfile,
  }) {
    return SearchState(
      query: query ?? this.query,
      sportSlug: clearSport ? null : (sportSlug ?? this.sportSlug),
      category: category ?? this.category,
      loadedOnce: loadedOnce ?? this.loadedOnce,
      gyms: gyms ?? this.gyms,
      sessions: sessions ?? this.sessions,
      openMats: openMats ?? this.openMats,
      athletes: athletes ?? this.athletes,
      athletesNeedCombatProfile: athletesNeedCombatProfile ?? this.athletesNeedCombatProfile,
    );
  }
}

class SearchNotifier extends StateNotifier<SearchState> {
  SearchNotifier() : super(SearchState());

  final _gymService = GymService();
  final _openMatService = OpenMatService();
  final _sessionService = GroupSessionService();
  final _sparringService = SparringService();
  final _userService = UserService();

  /// Bumped on every reload so a slow, stale response never overwrites a
  /// newer one (typing fast fires several loads).
  int _generation = 0;

  Future<void> ensureLoaded() async {
    if (!state.loadedOnce) await load();
  }

  void setQuery(String query) {
    final trimmed = query.trim();
    if (trimmed == state.query) return;
    state = state.copyWith(query: trimmed);
    load();
  }

  void setSport(String? slug) {
    if (slug == state.sportSlug) return;
    state = slug == null ? state.copyWith(clearSport: true) : state.copyWith(sportSlug: slug);
    load();
  }

  void setCategory(SearchCategory category) {
    state = state.copyWith(category: category);
  }

  Future<void> load() async {
    final generation = ++_generation;
    final query = state.query;
    final sport = state.sportSlug;
    final useSuggestions = state.showsSuggestions;

    state = state.copyWith(
      loadedOnce: true,
      gyms: state.gyms.copyWith(loading: true, clearError: true),
      sessions: state.sessions.copyWith(loading: true, clearError: true),
      openMats: state.openMats.copyWith(loading: true, clearError: true),
      athletes: state.athletes.copyWith(loading: true, clearError: true),
    );

    Future<void> run<T>(
      Future<List<T>> Function() fetch,
      SearchSection<T> Function(SearchState) read,
      SearchState Function(SearchState, SearchSection<T>) write,
    ) async {
      try {
        final items = await fetch();
        if (generation != _generation) return;
        state = write(state, read(state).copyWith(items: items, loading: false, clearError: true));
      } catch (e) {
        if (generation != _generation) return;
        state = write(state, read(state).copyWith(items: <T>[], loading: false, error: e.toString()));
      }
    }

    await Future.wait([
      run<GymModel>(
        () => _gymService.list(query: query, sport: sport),
        (s) => s.gyms,
        (s, v) => s.copyWith(gyms: v),
      ),
      run<GroupSessionModel>(
        () => _sessionService.list(query: query, sport: sport),
        (s) => s.sessions,
        (s, v) => s.copyWith(sessions: v),
      ),
      run<OpenMatModel>(
        () => _openMatService.list(query: query, sport: sport),
        (s) => s.openMats,
        (s, v) => s.copyWith(openMats: v),
      ),
      _loadAthletes(generation, query, useSuggestions),
    ]);
  }

  Future<void> _loadAthletes(int generation, String query, bool useSuggestions) async {
    try {
      final List<AthleteResult> items;
      var needsProfile = false;
      if (useSuggestions) {
        List<AthleteResult> suggestions;
        try {
          suggestions = await _sparringService.suggestions();
        } on ApiException catch (e) {
          // 400 = no 'combat' sport profile yet: not an error, just no list.
          if (e.statusCode != 400) rethrow;
          suggestions = <AthleteResult>[];
          needsProfile = true;
        }
        items = suggestions;
      } else {
        final users = await _userService.search(query);
        items = users.map((u) => AthleteResult(user: u)).toList();
      }
      if (generation != _generation) return;
      state = state.copyWith(
        athletes: state.athletes.copyWith(items: items, loading: false, clearError: true),
        athletesNeedCombatProfile: needsProfile,
      );
    } catch (e) {
      if (generation != _generation) return;
      state = state.copyWith(
        athletes: state.athletes.copyWith(items: <AthleteResult>[], loading: false, error: e.toString()),
        athletesNeedCombatProfile: false,
      );
    }
  }

  /// RSVP toggle for an open mat; throws the [ApiException] to the caller
  /// (the screen shows it in a SnackBar) and keeps the list unchanged.
  Future<void> toggleRsvp(OpenMatModel openMat) async {
    final updated = await _openMatService.setRsvp(openMat, going: !openMat.isRsvpedByMe);
    state = state.copyWith(
      openMats: state.openMats.copyWith(
        items: [for (final m in state.openMats.items) m.id == updated.id ? updated : m],
      ),
    );
  }

  Future<void> toggleEnrollment(GroupSessionModel session) async {
    final updated = await _sessionService.setEnrolled(session, enrolled: !session.isEnrolledByMe);
    state = state.copyWith(
      sessions: state.sessions.copyWith(
        items: [for (final s in state.sessions.items) s.id == updated.id ? updated : s],
      ),
    );
  }
}

final searchProvider = StateNotifierProvider<SearchNotifier, SearchState>((ref) {
  // Fresh (empty) state per account: rebuilt whenever the signed-in user changes.
  ref.watch(authProvider.select((s) => s.user?.id));
  return SearchNotifier();
});
