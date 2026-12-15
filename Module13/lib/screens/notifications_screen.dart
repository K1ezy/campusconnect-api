import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../models/notification.dart';
import '../services/api_service.dart';
import '../widgets/loading_error_widget.dart';

class NotificationsScreen extends StatefulWidget {
  final VoidCallback? onNotificationRead;

  const NotificationsScreen({super.key, this.onNotificationRead});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _isLoading = true;
  String? _error;
  List<AppNotification> _notifications = [];
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final result = await ApiService().getNotifications();
      final list = (result['notifications'] as List)
          .map(
            (j) => AppNotification.fromJson(Map<String, dynamic>.from(j as Map)),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _notifications = list;
        _unreadCount = result['unread_count'] as int? ?? 0;
        _isLoading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      final data = e.response?.data;
      setState(() {
        _error = (data is Map ? data['message'] as String? : null) ??
            'Could not load notifications.';
        _isLoading = false;
      });
    }
  }

  Future<void> _markAsRead(AppNotification n) async {
    if (n.isRead) return;
    try {
      await ApiService().markNotificationRead(n.id);
      if (!mounted) return;
      setState(() {
        final idx = _notifications.indexWhere((x) => x.id == n.id);
        if (idx != -1) {
          _notifications[idx] = AppNotification(
            id: n.id,
            title: n.title,
            message: n.message,
            type: n.type,
            isRead: true,
            readAt: DateTime.now().toIso8601String(),
            createdAt: n.createdAt,
          );
          _unreadCount = (_unreadCount - 1).clamp(0, 999);
        }
      });
      widget.onNotificationRead?.call();
    } on DioException catch (e) {
      if (!mounted) return;
      final data = e.response?.data;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (data is Map ? data['message'] as String? : null) ??
                'Failed to mark as read.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: LoadingErrorWidget(
          isLoading: _isLoading,
          error: _error,
          onRetry: _loadNotifications,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text('Notifications ($_unreadCount unread)')),
      body: _notifications.isEmpty
          ? const Center(child: Text('No notifications.'))
          : RefreshIndicator(
              onRefresh: _loadNotifications,
              child: ListView.builder(
                itemCount: _notifications.length,
                itemBuilder: (ctx, i) {
                  final n = _notifications[i];
                  return ListTile(
                    tileColor: n.isRead ? null : Colors.blue.shade50,
                    leading: Icon(
                      n.isRead
                          ? Icons.notifications_none
                          : Icons.notifications_active,
                      color: n.isRead ? Colors.grey : Colors.blue,
                    ),
                    title: Text(
                      n.title,
                      style: TextStyle(
                        fontWeight:
                            n.isRead ? FontWeight.normal : FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      n.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: n.isRead
                        ? null
                        : const Icon(Icons.circle, color: Colors.blue, size: 10),
                    onTap: () => _markAsRead(n),
                  );
                },
              ),
            ),
    );
  }
}
