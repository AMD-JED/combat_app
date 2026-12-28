import 'package:flutter/foundation.dart' show kIsWeb;

/// Central place for API configuration.
///
/// IMPORTANT — Base URL depends on where you run the app:
///   • Android Emulator  → http://10.0.2.2:8000/api/v1
///   • iOS Simulator     → http://localhost:8000/api/v1
///   • Real device       → http://<YOUR_PC_LAN_IP>:8000/api/v1  (e.g. http://192.168.1.5:8000/api/v1)
///   • Web (chrome)      → http://localhost:8000/api/v1
///
/// [_defaultBaseUrl] auto-picks a sane default: `10.0.2.2` only makes sense
/// inside the Android emulator's virtual network — a real browser (web-server,
/// Chrome, Edge...) has no idea what that address is and every request will
/// fail with "تعذّر الاتصال بالخادم" before it even leaves the machine. `kIsWeb`
/// is a compile-time constant, so this stays a `const` default like before.
/// You can still always override with `--dart-define=API_BASE_URL=...`.
class ApiConfig {
  static const String _defaultBaseUrl =
      kIsWeb ? 'http://localhost:8000/api/v1' : 'http://10.0.2.2:8000/api/v1';

  static const String _envBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: _defaultBaseUrl,
  );

  static final String baseUrl = resolveBaseUrl(_envBaseUrl, Uri.base);

  /// A value like `/api/v1` means "same server that served this web page".
  /// It must become absolute so the chat socket can derive ws:// / wss://.
  static String resolveBaseUrl(String value, Uri page) =>
      value.startsWith('/') ? '${page.origin}$value' : value;

  // Auth
  static const String register = '/auth/register';
  static const String login = '/auth/login';
  static const String refresh = '/auth/refresh';
  static const String me = '/auth/me';

  // Users
  static const String usersSearch = '/users/search';
  static String userProfile(String username) => '/users/$username';
  static String userFollowing(int userId) => '/users/$userId/following';
  static const String updateMe = '/users/me';
  static String toggleFollow(int userId) => '/users/$userId/follow';

  // Uploads
  static const String uploadAvatar = '/uploads/avatar';
  static const String uploadPostImage = '/uploads/post/image';
  static const String uploadPostVideo = '/uploads/post/video';
  static const String uploadMessageImage = '/uploads/message/image';
  static const String uploadMessageVideo = '/uploads/message/video';
  static const String uploadStoryImage = '/uploads/story/image';
  static const String uploadStoryVideo = '/uploads/story/video';
  static const String uploadReelVideo = '/uploads/reel/video';

  // Stories
  static const String stories = '/stories/';
  static const String storiesFeed = '/stories/feed';
  static String storyById(int id) => '/stories/$id';
  static String storyLike(int id) => '/stories/$id/like';
  static String storyReply(int id) => '/stories/$id/reply';
  static String storyViews(int id) => '/stories/$id/views';

  // Reels
  static const String reels = '/reels/';
  static const String reelsFeed = '/reels/feed';
  static String reelById(int id) => '/reels/$id';
  static String reelLike(int id) => '/reels/$id/like';
  static String reelComments(int id) => '/reels/$id/comments';

  // Gyms, open mats, group sessions, sparring suggestions
  static const String gyms = '/gyms/';
  static String gymById(int id) => '/gyms/$id';
  static String gymJoin(int id) => '/gyms/$id/join';
  static String gymLeave(int id) => '/gyms/$id/leave';
  static String gymOpenMats(int id) => '/gyms/$id/open-mats';
  static String gymSessions(int id) => '/gyms/$id/sessions';
  static const String openMats = '/open-mats/';
  static String openMatById(int id) => '/open-mats/$id';
  static String openMatRsvp(int id) => '/open-mats/$id/rsvp';
  static const String groupSessions = '/group-sessions/';
  static String groupSessionById(int id) => '/group-sessions/$id';
  static String groupSessionJoin(int id) => '/group-sessions/$id/join';
  static const String sparringSuggestions = '/sparring/suggestions';
  static const String sparringRequests = '/sparring/requests';
  static const String sparringIncoming = '/sparring/requests/incoming';
  static const String sparringOutgoing = '/sparring/requests/outgoing';
  static String sparringRespond(int id) => '/sparring/requests/$id/respond';

  // Notifications (v10)
  static const String notifications = '/notifications/';
  static const String notificationsUnreadCount = '/notifications/unread-count';
  static const String notificationsReadAll = '/notifications/read-all';
  static const String blocks = '/blocks';
  static String blockUser(int id) => '/blocks/$id';
  static const String reports = '/reports';
  static const String feedback = '/feedback';
  static const String notificationDeviceTokens = '/notifications/device-tokens';
  static String notificationRead(int id) => '/notifications/$id/read';
  static String notificationById(int id) => '/notifications/$id';

  // Posts
  static const String postsFeed = '/posts/feed';
  static const String createPost = '/posts/';
  static String deletePost(int id) => '/posts/$id';
  static String postReact(int id) => '/posts/$id/react';
  static String postComments(int id) => '/posts/$id/comments';

  // Messages (Direct Messaging)
  static const String conversations = '/messages/conversations';
  static String openConversation(int userId) =>
      '/messages/conversations/$userId';

  // Training log, session reminders and AI Coach
  static const String trainingSessions = '/training/sessions';
  static String trainingSessionById(int id) => '/training/sessions/$id';
  static const String reminders = '/reminders/';
  static String reminderById(int id) => '/reminders/$id';
  static const String coachChat = '/ai-coach/chat';
  static const String coachConversations = '/ai-coach/conversations';
  static String coachConversationById(int id) => '/ai-coach/conversations/$id';
  static String conversationMessages(int conversationId) =>
      '/messages/conversations/$conversationId/messages';
  static String markConversationRead(int conversationId) =>
      '/messages/conversations/$conversationId/read';
  static String deleteMessage(int messageId) => '/messages/$messageId';
  static const String messagesWs = '/messages/ws';

  // Sports (multi-sport — see app/api/v1/endpoints/sports.py)
  static const String sportsList = '/sports/';
  static const String mySportProfiles = '/sports/me/profiles';
  static String sportProfile(int profileId) => '/sports/me/profiles/$profileId';

  // Secure storage keys
  static const String accessTokenKey = 'combat_access_token';
  static const String refreshTokenKey = 'combat_refresh_token';
}
