import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'providers/auth_provider.dart';
import 'providers/welcome_provider.dart';
import 'screens/feedback/feedback_screen.dart';
import 'screens/moderation/blocked_users_screen.dart';
import 'screens/onboarding/terms_screen.dart';
import 'screens/onboarding/welcome_screen.dart';
import 'screens/splash/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/main_navigation_screen.dart';
import 'screens/feed/create_post_screen.dart';
import 'screens/coach/coach_screen.dart';
import 'screens/gyms/group_session_form_screen.dart';
import 'screens/gyms/gym_detail_screen.dart';
import 'screens/gyms/gym_form_screen.dart';
import 'screens/gyms/open_mat_form_screen.dart';
import 'screens/training/training_log_screen.dart';
import 'screens/training/training_screen.dart';
import 'screens/notifications/notifications_screen.dart';
import 'screens/sparring/sparring_post_screen.dart';
import 'screens/sparring/sparring_requests_screen.dart';
import 'screens/profile/edit_profile_screen.dart';
import 'screens/profile/public_profile_screen.dart';
import 'screens/programs/program_day_screen.dart';
import 'screens/programs/program_detail_screen.dart';
import 'screens/programs/program_form_screen.dart';
import 'screens/programs/programs_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'screens/messages/chat_screen.dart';
import 'screens/reels/create_reel_screen.dart';
import 'screens/stories/create_story_screen.dart';
import 'screens/stories/story_viewer_screen.dart';
import 'models/gym_model.dart';
import 'models/user_model.dart';

class _AuthRouterRefresh extends ChangeNotifier {
  _AuthRouterRefresh(Ref ref) {
    ref.listen<AuthState>(authProvider, (previous, next) {
      if (previous?.status != next.status) {
        notifyListeners();
      }
    });
    ref.listen<bool?>(welcomeAcceptedProvider, (previous, next) {
      if (previous != next) notifyListeners();
    });
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRouterRefresh(ref);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final isSplash = state.matchedLocation == '/';
      final isAuthRoute = state.matchedLocation.startsWith('/login') ||
          state.matchedLocation.startsWith('/register');

      if (authState.status == AuthStatus.unknown) {
        return isSplash ? null : '/';
      }

      final loggedIn = authState.status == AuthStatus.authenticated;

      final loc = state.matchedLocation;
      final isWelcome = loc == '/welcome';
      final isTerms = loc == '/terms';
      final welcome = ref.read(welcomeAcceptedProvider);

      if (!loggedIn && isWelcome) return '/login';
      if (!loggedIn && !isAuthRoute && !isTerms) return '/login';
      // Intro + terms acceptance is mandatory once per device.
      if (loggedIn && welcome == false && !isWelcome && !isTerms) return '/welcome';
      if (loggedIn && welcome == true && isWelcome) return '/main';
      if (loggedIn && (isAuthRoute || isSplash)) return '/main';

      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/register', builder: (context, state) => const RegisterScreen()),
      GoRoute(path: '/welcome', builder: (context, state) => const WelcomeScreen()),
      GoRoute(path: '/terms', builder: (context, state) => const TermsScreen()),
      GoRoute(path: '/feedback', builder: (context, state) => const FeedbackScreen()),
      GoRoute(path: '/blocked', builder: (context, state) => const BlockedUsersScreen()),
      GoRoute(path: '/main', builder: (context, state) => const MainNavigationScreen()),
      GoRoute(path: '/create-post', builder: (context, state) => const CreatePostScreen()),
      GoRoute(
        path: '/profile/edit',
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/u/:username',
        builder: (context, state) => PublicProfileScreen(
          username: state.pathParameters['username']!,
        ),
      ),
      GoRoute(
        path: '/messages/:conversationId',
        builder: (context, state) {
          final conversationId = int.parse(state.pathParameters['conversationId']!);
          final otherUser = state.extra as UserModel;
          // `?challenge=1` (Search's challenge button) pre-fills the sparring
          // invitation in the text box; the person still presses send.
          final challenge = state.uri.queryParameters['challenge'] == '1';
          return ChatScreen(
            conversationId: conversationId,
            otherUser: otherUser,
            prefillChallenge: challenge,
          );
        },
      ),
      GoRoute(path: '/training', builder: (context, state) => const TrainingScreen()),
      GoRoute(path: '/training/log', builder: (context, state) => const TrainingLogScreen()),
      GoRoute(path: '/coach', builder: (context, state) => const CoachScreen()),
      GoRoute(path: '/notifications', builder: (context, state) => const NotificationsScreen()),
      GoRoute(path: '/sparring', builder: (context, state) => const SparringRequestsScreen()),
      GoRoute(path: '/sparring/post', builder: (context, state) => const SparringPostScreen()),
      GoRoute(
        path: '/programs',
        builder: (context, state) => ProgramsScreen(
          coachId: int.tryParse(state.uri.queryParameters['coach'] ?? ''),
        ),
      ),
      // `new` routes must come before the `:id` ones.
      GoRoute(path: '/programs/new', builder: (context, state) => const ProgramFormScreen()),
      GoRoute(
        path: '/programs/:id',
        builder: (context, state) => ProgramDetailScreen(
          programId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
        ),
      ),
      GoRoute(
        path: '/programs/:id/edit',
        builder: (context, state) => ProgramFormScreen(
          programId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
        ),
      ),
      GoRoute(
        path: '/programs/:id/days/new',
        builder: (context, state) => ProgramDayScreen(
          programId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
        ),
      ),
      GoRoute(
        path: '/programs/:id/days/:week/:day',
        builder: (context, state) => ProgramDayScreen(
          programId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
          week: int.tryParse(state.pathParameters['week'] ?? ''),
          day: int.tryParse(state.pathParameters['day'] ?? ''),
        ),
      ),
      // `/gyms/new` must come before `/gyms/:id`.
      GoRoute(path: '/gyms/new', builder: (context, state) => const GymFormScreen()),
      GoRoute(
        path: '/gyms/:id/edit',
        builder: (context, state) => GymFormScreen(gym: state.extra as GymModel?),
      ),
      GoRoute(
        path: '/gyms/:id/open-mats/new',
        builder: (context, state) => OpenMatFormScreen(gymId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0),
      ),
      GoRoute(
        path: '/gyms/:id/sessions/new',
        builder: (context, state) => GroupSessionFormScreen(
          gymId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
          gymSports: (state.extra as List<String>?) ?? const [],
        ),
      ),
      GoRoute(
        path: '/gyms/:id',
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '');
          return GymDetailScreen(gymId: id ?? 0);
        },
      ),
      GoRoute(
        path: '/reels/create',
        builder: (context, state) => const CreateReelScreen(),
      ),
      GoRoute(
        path: '/stories/create',
        builder: (context, state) => const CreateStoryScreen(),
      ),
      GoRoute(
        path: '/stories/view',
        builder: (context, state) {
          // `extra` is lost on a web reload; the viewer then closes itself.
          final extra = state.extra;
          final groupIndex = extra is StoryViewerArgs ? extra.groupIndex : -1;
          return StoryViewerScreen(initialGroupIndex: groupIndex);
        },
      ),
    ],
  );
});
