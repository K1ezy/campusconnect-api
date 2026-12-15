import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../models/schedule.dart';
import '../services/api_service.dart';
import '../widgets/loading_error_widget.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  String? _error;
  ScheduleData? _schedule;
  TabController? _tabController;

  @override
  void initState() {
    super.initState();
    _loadSchedule();
  }

  Future<void> _loadSchedule() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await ApiService().getSchedule();
      if (!mounted) return;
      _tabController?.dispose();
      setState(() {
        _schedule = data;
        _isLoading = false;
        _tabController = TabController(
          length: data.weeklySchedule.length,
          vsync: this,
          initialIndex: _getTodayIndex(data.weeklySchedule),
        );
      });
    } on DioException catch (e) {
      if (!mounted) return;
      final data = e.response?.data;
      setState(() {
        _error = (data is Map ? data['message'] as String? : null) ??
            'Could not load schedule.';
        _isLoading = false;
      });
    }
  }

  int _getTodayIndex(List<DaySchedule> days) {
    const names = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    final today = names[DateTime.now().weekday - 1];
    final idx = days.indexWhere((d) => d.day == today);
    return idx == -1 ? 0 : idx;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Schedule')),
        body: LoadingErrorWidget(
          isLoading: _isLoading,
          error: _error,
          onRetry: _loadSchedule,
        ),
      );
    }
    if (_schedule == null || _tabController == null) {
      return const Scaffold(
        body: Center(child: Text('No schedule data.')),
      );
    }

    final days = _schedule!.weeklySchedule;
    final summary = _schedule!.summary;

    return Scaffold(
      appBar: AppBar(
        title: Text("Schedule — ${_schedule!.student['name'] ?? ''}"),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: days
              .map((d) => Tab(text: d.day.length >= 3 ? d.day.substring(0, 3) : d.day))
              .toList(),
        ),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            color: Colors.blue.shade50,
            child: Text(
              "${summary['total_subjects'] ?? 0} subjects · "
              "${summary['total_units'] ?? 0} units · "
              "${summary['school_year'] ?? ''} ${summary['semester'] ?? ''} Sem",
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: days.map(_buildDayView).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayView(DaySchedule day) {
    if (day.classes.isEmpty) {
      return const Center(child: Text('No classes on this day.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: day.classes.length,
      itemBuilder: (ctx, i) {
        final c = day.classes[i];
        final code = (c['subject_code'] as String? ?? '--');
        final badge = code.length >= 2 ? code.substring(0, 2) : code;
        return Card(
          child: ListTile(
            leading: CircleAvatar(child: Text(badge)),
            title: Text(c['subject_name'] as String? ?? code),
            subtitle: Text(
              "${c['room'] ?? ''} · ${c['time_start'] ?? ''}-${c['time_end'] ?? ''}",
            ),
            trailing: Text(c['instructor'] as String? ?? ''),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }
}
