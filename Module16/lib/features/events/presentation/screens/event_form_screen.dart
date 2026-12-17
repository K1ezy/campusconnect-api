import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/campus_event.dart';
import '../providers/event_provider.dart';

class EventFormScreen extends ConsumerStatefulWidget {
  final CampusEvent? event;

  const EventFormScreen({super.key, this.event});

  @override
  ConsumerState<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends ConsumerState<EventFormScreen> {
  static const _categories = [
    'University Event',
    'Academic',
    'Career',
    'Sports',
    'Cultural',
    'Social',
  ];

  final _formKey = GlobalKey<FormState>();
  late final _titleCtrl = TextEditingController(text: widget.event?.title);
  late final _descCtrl = TextEditingController(text: widget.event?.description);
  late final _locationCtrl =
      TextEditingController(text: widget.event?.location);
  late final _capacityCtrl = TextEditingController(
    text: (widget.event?.capacity ?? 100).toString(),
  );
  late final _emailCtrl =
      TextEditingController(text: widget.event?.contactEmail);

  late String _category = _categories.contains(widget.event?.category)
      ? widget.event!.category
      : 'University Event';
  late DateTime _date = (widget.event != null
          ? DateTime.tryParse(widget.event!.date)
          : null) ??
      DateTime.now().add(const Duration(days: 7));
  late TimeOfDay _timeStart = _parseTime(widget.event?.timeStart, 9, 0);
  late TimeOfDay _timeEnd = _parseTime(widget.event?.timeEnd, 12, 0);
  late DateTime? _deadline = widget.event?.registrationDeadline != null
      ? DateTime.tryParse(widget.event!.registrationDeadline!)
      : null;
  late bool _isFree = widget.event?.isFree ?? true;
  bool _isSaving = false;

  bool get _isEdit => widget.event != null;

  static TimeOfDay _parseTime(String? raw, int defH, int defM) {
    if (raw == null || raw.isEmpty) return TimeOfDay(hour: defH, minute: defM);
    final parts = raw.split(':');
    if (parts.length < 2) return TimeOfDay(hour: defH, minute: defM);
    return TimeOfDay(
      hour: int.tryParse(parts[0]) ?? defH,
      minute: int.tryParse(parts[1]) ?? defM,
    );
  }

  String _formatDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _formatTimeSql(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _locationCtrl.dispose();
    _capacityCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(now) && !_isEdit ? now : _date,
      firstDate: _isEdit ? DateTime(2024) : now,
      lastDate: now.add(const Duration(days: 730)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline ?? _date,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: _date,
    );
    if (picked != null) setState(() => _deadline = picked);
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _timeStart : _timeEnd,
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _timeStart = picked;
        } else {
          _timeEnd = picked;
        }
      });
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final startMins = _timeStart.hour * 60 + _timeStart.minute;
    final endMins = _timeEnd.hour * 60 + _timeEnd.minute;
    if (endMins <= startMins) {
      _showError('End time must be after start time.');
      return;
    }

    setState(() => _isSaving = true);

    final payload = <String, dynamic>{
      'title': _titleCtrl.text.trim(),
      'description': _descCtrl.text.trim(),
      'location': _locationCtrl.text.trim(),
      'date': _formatDate(_date),
      'time_start': _formatTimeSql(_timeStart),
      'time_end': _formatTimeSql(_timeEnd),
      'category': _category,
      'capacity': int.parse(_capacityCtrl.text.trim()),
      'is_free': _isFree,
      if (_deadline != null) 'registration_deadline': _formatDate(_deadline!),
      if (_emailCtrl.text.trim().isNotEmpty)
        'contact_email': _emailCtrl.text.trim(),
    };

    try {
      if (_isEdit) {
        await ref
            .read(eventListProvider.notifier)
            .updateEvent(widget.event!.id, payload);
      } else {
        await ref.read(eventListProvider.notifier).createEvent(payload);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Event ${_isEdit ? "updated" : "created"} successfully!',
            ),
          ),
        );
        context.pop();
      }
    } on ClientException catch (e) {
      _showError(e.message, validationErrors: e.errors);
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String msg, {Map<String, dynamic>? validationErrors}) {
    final detail = validationErrors?.entries
        .map((e) =>
            '${e.key}: ${e.value is List ? (e.value as List).join(", ") : e.value}')
        .join('\n');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(detail ?? msg),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Event' : 'New Event'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Event Title *',
                  prefixIcon: Icon(Icons.event_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Event title is required.'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _descCtrl,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Description *',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Description is required.'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _locationCtrl,
                decoration: const InputDecoration(
                  labelText: 'Location *',
                  prefixIcon: Icon(Icons.location_on_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Location is required.'
                    : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'Category *',
                  prefixIcon: Icon(Icons.category_outlined),
                  border: OutlineInputBorder(),
                ),
                items: _categories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => setState(() => _category = v!),
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined),
                title: const Text('Event Date *'),
                subtitle: Text(_formatDate(_date)),
                trailing: TextButton(
                  onPressed: _pickDate,
                  child: const Text('Change'),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickTime(isStart: true),
                      icon: const Icon(Icons.schedule, size: 18),
                      label: Text('Start: ${_timeStart.format(context)}'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickTime(isStart: false),
                      icon: const Icon(Icons.schedule, size: 18),
                      label: Text('End: ${_timeEnd.format(context)}'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _capacityCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Capacity (Seats) *',
                  prefixIcon: Icon(Icons.people_outline),
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final n = int.tryParse((v ?? '').trim());
                  if (n == null || n < 1) {
                    return 'Enter a valid capacity (>= 1).';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Free Event'),
                subtitle: const Text('No registration fee required'),
                value: _isFree,
                onChanged: (v) => setState(() => _isFree = v),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.lock_clock_outlined),
                title: const Text('Registration Deadline (optional)'),
                subtitle: Text(
                  _deadline == null ? 'Open until event date' : _formatDate(_deadline!),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_deadline != null)
                      IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() => _deadline = null),
                      ),
                    TextButton(
                      onPressed: _pickDeadline,
                      child: const Text('Pick'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Contact Email (optional)',
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _isSaving ? null : _submit,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(_isEdit ? Icons.save_outlined : Icons.add),
                label: Text(_isEdit ? 'Save Changes' : 'Create Event'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
