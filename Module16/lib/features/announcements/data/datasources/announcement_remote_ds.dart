import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/announcement.dart';

class AnnouncementRemoteDataSource {
  final Dio _dio;

  AnnouncementRemoteDataSource({Dio? dio}) : _dio = dio ?? DioClient().dio;

  Future<List<CampusAnnouncement>> getAnnouncements({String? category}) async {
    try {
      final response = await _dio.get(
        ApiConstants.announcements,
        queryParameters: {
          if (category != null && category.isNotEmpty) 'category': category,
        },
      );
      final raw = Map<String, dynamic>.from(response.data as Map);
      final list = (raw['data'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => CampusAnnouncement.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return list;
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<CampusAnnouncement> createAnnouncement(
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await _dio.post(ApiConstants.announcements, data: data);
      final raw = Map<String, dynamic>.from(response.data as Map);
      return CampusAnnouncement.fromJson(
        Map<String, dynamic>.from(raw['data'] as Map),
      );
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<CampusAnnouncement> updateAnnouncement(
    int id,
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await _dio.put(ApiConstants.announcement(id), data: data);
      final raw = Map<String, dynamic>.from(response.data as Map);
      return CampusAnnouncement.fromJson(
        Map<String, dynamic>.from(raw['data'] as Map),
      );
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<void> deleteAnnouncement(int id) async {
    try {
      await _dio.delete(ApiConstants.announcement(id));
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }
}
