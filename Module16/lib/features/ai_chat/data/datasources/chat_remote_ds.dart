import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/chat_message.dart';
import '../models/chat_message_model.dart';

class ChatRemoteDataSource {
  final Dio _dio;

  ChatRemoteDataSource({Dio? dio}) : _dio = dio ?? DioClient().dio;

  Future<ChatMessage> sendMessage(
    String message, {
    String? conversationId,
  }) async {
    try {
      final response = await _dio.post(
        ApiConstants.chatbot,
        data: {
          'message': message,
          if (conversationId != null && conversationId.isNotEmpty)
            'conversation_id': conversationId,
        },
      );
      final raw = Map<String, dynamic>.from(response.data as Map);
      final payload = Map<String, dynamic>.from(raw['data'] as Map);
      return ChatMessageModel.fromReplyJson(payload);
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<List<ChatMessage>> getHistory() async {
    try {
      final response = await _dio.get(ApiConstants.chatbotHistory);
      final raw = Map<String, dynamic>.from(response.data as Map);
      final rows = (raw['data'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList()
          .reversed; // oldest -> newest
      final messages = <ChatMessage>[];
      for (final row in rows) {
        messages.addAll(ChatMessageModel.fromHistoryRow(row));
      }
      return messages;
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<AiProviderInfo> getProviderInfo() async {
    try {
      final response = await _dio.get(ApiConstants.chatbotInfo);
      final raw = Map<String, dynamic>.from(response.data as Map);
      final payload = Map<String, dynamic>.from(raw['data'] as Map);
      return ChatMessageModel.providerInfoFromJson(payload);
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<int> clearConversation(String conversationId) async {
    try {
      final response = await _dio.delete(
        ApiConstants.chatbotConversation(conversationId),
      );
      final raw = Map<String, dynamic>.from(response.data as Map);
      final payload = Map<String, dynamic>.from(raw['data'] as Map);
      return (payload['deleted_count'] ?? 0) as int;
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }
}
