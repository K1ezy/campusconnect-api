import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../models/announcement.dart';
import '../services/api_service.dart';
import '../widgets/announcement_card.dart';
import '../widgets/loading_error_widget.dart';

class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen({super.key});

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  bool _isLoading = true;
  String? _error;
  List<Announcement> _announcements = [];

  @override
  void initState() {
    super.initState();
    _loadAnnouncements();
  }

  Future<void> _loadAnnouncements() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await ApiService().getAnnouncements();
      if (!mounted) return;
      setState(() {
        _announcements = data;
        _isLoading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      final message = _formatDioError(e, 'Could not load announcements.');
      setState(() {
        _error = message;
        _isLoading = false;
      });
    }
  }

  String _formatDioError(DioException e, String fallback) {
    if (e.type == DioExceptionType.connectionError) {
      return 'No internet connection. Check your WiFi.';
    }
    if (e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionTimeout) {
      return 'Connection timed out. Please try again.';
    }
    final data = e.response?.data;
    if (data is Map && data['message'] is String) {
      return data['message'] as String;
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Announcements')),
        body: LoadingErrorWidget(
          isLoading: _isLoading,
          error: _error,
          onRetry: _loadAnnouncements,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Announcements')),
      body: RefreshIndicator(
        onRefresh: _loadAnnouncements,
        child: _announcements.isEmpty
            ? const Center(child: Text('No announcements available.'))
            : ListView.builder(
                padding: const EdgeInsets.all(8),
                itemCount: _announcements.length,
                itemBuilder: (ctx, i) =>
                    AnnouncementCard(announcement: _announcements[i]),
              ),
      ),
    );
  }
}
