import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../models/event.dart';
import '../services/api_service.dart';
import '../widgets/event_card.dart';
import '../widgets/loading_error_widget.dart';

class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  bool _isLoading = true;
  String? _error;
  List<Event> _events = [];
  final Set<int> _rsvpInProgress = {};

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await ApiService().getEvents();
      if (!mounted) return;
      setState(() {
        _events = data;
        _isLoading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      final data = e.response?.data;
      setState(() {
        _error = (data is Map ? data['message'] as String? : null) ??
            (e.type == DioExceptionType.connectionError
                ? 'No internet connection. Check your WiFi.'
                : 'Could not load events.');
        _isLoading = false;
      });
    }
  }

  Future<void> _rsvp(Event event) async {
    setState(() => _rsvpInProgress.add(event.id));
    try {
      await ApiService().rsvpToEvent(event.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('RSVP confirmed for ${event.title}!')),
      );
      _loadEvents();
    } on DioException catch (e) {
      if (!mounted) return;
      final data = e.response?.data;
      final msg = (data is Map ? data['message'] as String? : null) ??
          'RSVP failed.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) {
        setState(() => _rsvpInProgress.remove(event.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Events')),
        body: LoadingErrorWidget(
          isLoading: _isLoading,
          error: _error,
          onRetry: _loadEvents,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Events')),
      body: RefreshIndicator(
        onRefresh: _loadEvents,
        child: _events.isEmpty
            ? const Center(child: Text('No upcoming events.'))
            : ListView.builder(
                itemCount: _events.length,
                itemBuilder: (ctx, i) {
                  final e = _events[i];
                  return EventCard(
                    event: e,
                    inProgress: _rsvpInProgress.contains(e.id),
                    onRsvp: () => _rsvp(e),
                  );
                },
              ),
      ),
    );
  }
}
