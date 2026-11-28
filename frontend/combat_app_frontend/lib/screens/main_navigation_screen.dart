import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../providers/conversations_provider.dart';
import '../providers/notifications_provider.dart';
import '../providers/sparring_provider.dart';
import '../providers/sports_provider.dart';
import 'feed/feed_screen.dart';
import 'messages/conversations_screen.dart';
import 'profile/profile_screen.dart';
import 'quick_create_sheet.dart';
import 'reels/reels_screen.dart';
import 'search/search_screen.dart';

class MainNavigationScreen extends ConsumerStatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  ConsumerState<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends ConsumerState<MainNavigationScreen> with WidgetsBindingObserver {
  int _selectedIndex = 0;

  // PAGE indexes (the IndexedStack). The bar has one more slot: the centre
  // "+" at bar index 2 opens the quick-create sheet and is not a page.
  static const int _reelsIndex = 1;
  static const int _searchIndex = 2;
  static const int _plusBarIndex = 2;

  int get _barIndex => _selectedIndex < _plusBarIndex ? _selectedIndex : _selectedIndex + 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() => ref.read(notificationsProvider.notifier).refreshCount());
    // Load the conversation list once at startup so the unread badge is
    // accurate even before the person opens the Messages tab.
    Future.microtask(() => ref.read(conversationsProvider.notifier).fetchConversations());
    // Pending sparring requests drive the badge on the feed header icon.
    Future.microtask(() => ref.read(sparringInboxProvider.notifier).load());
    // Load sport profiles so the app can tint itself with the user's
    // primary sport accent (see currentSportAccentProvider).
    Future.microtask(() => ref.read(sportProfilesProvider.notifier).fetchMyProfiles());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// No FCM yet: refresh the badges whenever the app comes back to the front.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(notificationsProvider.notifier).refreshCount();
      ref.read(sparringInboxProvider.notifier).load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final totalUnread = ref.watch(conversationsProvider).totalUnread;
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurfaceVariant;

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          const FeedScreen(),
          // The IndexedStack keeps hidden tabs alive: tell Reels when it is
          // really on screen so it pauses the video otherwise.
          ReelsScreen(isActive: _selectedIndex == _reelsIndex),
          SearchScreen(isActive: _selectedIndex == _searchIndex),
          const ConversationsScreen(),
          const ProfileScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _barIndex,
        onDestinationSelected: (index) {
          if (index == _plusBarIndex) {
            showQuickCreateSheet(context);
            return;
          }
          setState(() => _selectedIndex = index < _plusBarIndex ? index : index - 1);
        },
        backgroundColor: theme.cardTheme.color,
        indicatorColor: accent.withValues(alpha: 0.15),
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.dynamic_feed_outlined, color: muted),
            selectedIcon: Icon(Icons.dynamic_feed, color: accent),
            label: l10n.feedTab,
          ),
          NavigationDestination(
            icon: Icon(Icons.play_circle_outline, color: muted),
            selectedIcon: Icon(Icons.play_circle, color: accent),
            label: l10n.reelsTab,
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle, color: accent, size: 34),
            label: l10n.createTab,
          ),
          NavigationDestination(
            icon: Icon(Icons.search_outlined, color: muted),
            selectedIcon: Icon(Icons.search, color: accent),
            label: l10n.searchTab,
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: totalUnread > 0,
              label: Text('$totalUnread'),
              backgroundColor: accent,
              child: Icon(Icons.chat_bubble_outline, color: muted),
            ),
            selectedIcon: Badge(
              isLabelVisible: totalUnread > 0,
              label: Text('$totalUnread'),
              backgroundColor: accent,
              child: Icon(Icons.chat_bubble, color: accent),
            ),
            label: l10n.messagesTab,
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline, color: muted),
            selectedIcon: Icon(Icons.person, color: accent),
            label: l10n.profileTab,
          ),
        ],
      ),
    );
  }
}
