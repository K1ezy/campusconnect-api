import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../models/student_model.dart';

class StudentRemoteDataSource {
  final Dio _dio;

  StudentRemoteDataSource({Dio? dio}) : _dio = dio ?? DioClient().dio;

  Future<Map<String, dynamic>> getStudents({
    int page = 1,
    String? search,
  }) async {
    try {
      final response = await _dio.get(
        ApiConstants.students,
        queryParameters: {
          'page': page,
          'per_page': ApiConstants.defaultPerPage,
          if (search != null && search.isNotEmpty) 'search': search,
        },
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      final meta = data['meta'] is Map
          ? Map<String, dynamic>.from(data['meta'] as Map)
          : null;
      final items = (data['data'] as List)
          .map((e) => StudentModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      return {
        'students': items,
        'total': (meta?['total'] ?? data['total'] ?? items.length) as int,
        'last_page': (meta?['last_page'] ?? data['last_page'] ?? 1) as int,
      };
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<StudentModel> getStudent(int id) async {
    try {
      final response = await _dio.get(ApiConstants.student(id));
      final raw = Map<String, dynamic>.from(response.data as Map);
      final payload = raw['data'] is Map
          ? Map<String, dynamic>.from(raw['data'] as Map)
          : raw;
      return StudentModel.fromJson(payload);
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<StudentModel> createStudent(Map<String, dynamic> data) async {
    try {
      final response = await _dio.post(ApiConstants.students, data: data);
      return StudentModel.fromJson(
        Map<String, dynamic>.from(response.data['data'] as Map),
      );
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<StudentModel> updateStudent(int id, Map<String, dynamic> data) async {
    try {
      final response = await _dio.put(ApiConstants.student(id), data: data);
      return StudentModel.fromJson(
        Map<String, dynamic>.from(response.data['data'] as Map),
      );
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }

  Future<void> deleteStudent(int id) async {
    try {
      await _dio.delete(ApiConstants.student(id));
    } on DioException catch (e) {
      throw DioClient.extractAppException(e);
    }
  }
}
