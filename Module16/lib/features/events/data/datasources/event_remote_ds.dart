import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/campus_event.dart';

class EventRemoteDataSource {
  final Dio _dio;

  EventRemoteDataSource({Dio? dio}) : _dio = dio ?? DioClient().dio;

  Future<List<CampusEvent>> getEvents() async {
    try {
      final response = await _dio.get(ApiConstants.events);
      final raw = Map<String, dynamic>.from(response.data as Map);
      return (raw['data'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => CampusEvent.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<CampusEvent> createEvent(Map<String, dynamic> data) async {
    try {
      final response = await _dio.post(ApiConstants.events, data: data);
      final raw = Map<String, dynamic>.from(response.data as Map);
      return CampusEvent.fromJson(
        Map<String, dynamic>.from(raw['data'] as Map),
      );
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<CampusEvent> updateEvent(int id, Map<String, dynamic> data) async {
    try {
      final response = await _dio.put(ApiConstants.event(id), data: data);
      final raw = Map<String, dynamic>.from(response.data as Map);
      return CampusEvent.fromJson(
        Map<String, dynamic>.from(raw['data'] as Map),
      );
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<void> deleteEvent(int id) async {
    try {
      await _dio.delete(ApiConstants.event(id));
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<String> rsvpEvent(int id) async {
    try {
      final response = await _dio.post(ApiConstants.eventRsvp(id));
      final raw = Map<String, dynamic>.from(response.data as Map);
      return (raw['message'] ?? 'RSVP confirmed!') as String;
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }
}
