import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/event_remote_ds.dart';
import '../../domain/entities/campus_event.dart';

final eventRemoteDsProvider = Provider<EventRemoteDataSource>(
  (ref) => EventRemoteDataSource(),
);

class EventListState {
  final List<CampusEvent> items;
  final bool isLoading;
  final String? error;
  final Set<int> rsvpingIds;

  const EventListState({
    this.items = const [],
    this.isLoading = false,
    this.error,
    this.rsvpingIds = const {},
  });

  EventListState copyWith({
    List<CampusEvent>? items,
    bool? isLoading,
    String? error,
    bool clearError = false,
    Set<int>? rsvpingIds,
  }) =>
      EventListState(
        items: items ?? this.items,
        isLoading: isLoading ?? this.isLoading,
        error: clearError ? null : (error ?? this.error),
        rsvpingIds: rsvpingIds ?? this.rsvpingIds,
      );
}

class EventListNotifier extends AutoDisposeNotifier<EventListState> {
  @override
  EventListState build() {
    Future.microtask(fetchEvents);
    return const EventListState(isLoading: true);
  }

  EventRemoteDataSource get _ds => ref.read(eventRemoteDsProvider);

  Future<void> fetchEvents() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final list = await _ds.getEvents();
      state = state.copyWith(items: list, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> createEvent(Map<String, dynamic> data) async {
    final created = await _ds.createEvent(data);
    final updated = [created, ...state.items]
      ..sort((a, b) => a.date.compareTo(b.date));
    state = state.copyWith(items: updated, clearError: true);
  }

  Future<void> updateEvent(int id, Map<String, dynamic> data) async {
    final updatedItem = await _ds.updateEvent(id, data);
    final updated = state.items
        .map((e) => e.id == id ? updatedItem : e)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    state = state.copyWith(items: updated, clearError: true);
  }

  Future<void> deleteEvent(int id) async {
    final prev = state.items;
    state = state.copyWith(
      items: state.items.where((e) => e.id != id).toList(),
    );
    try {
      await _ds.deleteEvent(id);
    } catch (e) {
      state = state.copyWith(items: prev, error: e.toString());
      rethrow;
    }
  }

  Future<String> rsvpEvent(int id) async {
    state = state.copyWith(rsvpingIds: {...state.rsvpingIds, id});
    try {
      final message = await _ds.rsvpEvent(id);
      final updated = state.items.map((e) {
        if (e.id != id) return e;
        final nextCount = e.rsvpCount + 1;
        final nextSeats = (e.seatsAvailable - 1).clamp(0, e.capacity);
        return e.copyWith(
          hasRsvped: true,
          rsvpCount: nextCount,
          seatsAvailable: nextSeats,
          isFull: nextSeats <= 0,
        );
      }).toList();
      final nextBusy = {...state.rsvpingIds}..remove(id);
      state = state.copyWith(
        items: updated,
        rsvpingIds: nextBusy,
        clearError: true,
      );
      return message;
    } catch (e) {
      final nextBusy = {...state.rsvpingIds}..remove(id);
      state = state.copyWith(rsvpingIds: nextBusy);
      rethrow;
    }
  }
}

final eventListProvider =
    AutoDisposeNotifierProvider<EventListNotifier, EventListState>(
  EventListNotifier.new,
);
