import 'sparring_request_model.dart';

/// One message of an AI Coach conversation (`AICoachMessageResponse`).
class CoachMessage {
  final int id;
  final String role; // user | assistant
  final String content;
  final DateTime createdAt;

  const CoachMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
  });

  bool get isUser => role == 'user';

  factory CoachMessage.fromJson(Map<String, dynamic> json) {
    return CoachMessage(
      id: json['id'] as int,
      role: json['role'] as String? ?? 'assistant',
      content: json['content'] as String? ?? '',
      createdAt: SparringRequestModel.parseUtc(json['created_at'] as String?) ?? DateTime.now(),
    );
  }
}

/// `AICoachConversationResponse` — a row of the history list.
class CoachConversation {
  final int id;
  final String title;
  final DateTime createdAt;

  const CoachConversation({required this.id, required this.title, required this.createdAt});

  factory CoachConversation.fromJson(Map<String, dynamic> json) {
    return CoachConversation(
      id: json['id'] as int,
      title: json['title'] as String? ?? '',
      createdAt: SparringRequestModel.parseUtc(json['created_at'] as String?) ?? DateTime.now(),
    );
  }
}

/// `AICoachChatResponse`: the stored user message and the coach's reply.
class CoachReply {
  final int conversationId;
  final CoachMessage userMessage;
  final CoachMessage assistantMessage;

  const CoachReply({
    required this.conversationId,
    required this.userMessage,
    required this.assistantMessage,
  });

  factory CoachReply.fromJson(Map<String, dynamic> json) {
    return CoachReply(
      conversationId: json['conversation_id'] as int,
      userMessage: CoachMessage.fromJson(json['user_message'] as Map<String, dynamic>),
      assistantMessage: CoachMessage.fromJson(json['assistant_message'] as Map<String, dynamic>),
    );
  }
}
