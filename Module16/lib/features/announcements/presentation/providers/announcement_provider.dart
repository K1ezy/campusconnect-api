import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/announcement_remote_ds.dart';
import '../../domain/entities/announcement.dart';

final announcementRemoteDsProvider = Provider<AnnouncementRemoteDataSource>(
  (ref) => AnnouncementRemoteDataSource(),
);

class AnnouncementListState {
  final List<CampusAnnouncement> items;
  final bool isLoading;
  final String? error;
  final String? selectedCategory;

  const AnnouncementListState({
    this.items = const [],
    this.isLoading = false,
    this.error,
    this.selectedCategory,
  });

  AnnouncementListState copyWith({
    List<CampusAnnouncement>? items,
    bool? isLoading,
    String? error,
    bool clearError = false,
    String? selectedCategory,
    bool clearCategory = false,
  }) =>
      AnnouncementListState(
        items: items ?? this.items,
        isLoading: isLoading ?? this.isLoading,
        error: clearError ? null : (error ?? this.error),
        selectedCategory: clearCategory
            ? null
            : (selectedCategory ?? this.selectedCategory),
      );
}

class AnnouncementListNotifier
    extends AutoDisposeNotifier<AnnouncementListState> {
  @override
  AnnouncementListState build() {
    Future.microtask(fetchAnnouncements);
    return const AnnouncementListState(isLoading: true);
  }

  AnnouncementRemoteDataSource get _ds =>
      ref.read(announcementRemoteDsProvider);

  Future<void> fetchAnnouncements({String? category, bool clearFilter = false}) async {
    final activeCategory =
        clearFilter ? null : (category ?? state.selectedCategory);
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      selectedCategory: activeCategory,
      clearCategory: activeCategory == null,
    );
    try {
      final list = await _ds.getAnnouncements(category: activeCategory);
      state = state.copyWith(items: list, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> createAnnouncement(Map<String, dynamic> data) async {
    final created = await _ds.createAnnouncement(data);
    final updated = [created, ...state.items];
    updated.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.createdAt.compareTo(a.createdAt);
    });
    state = state.copyWith(items: updated, clearError: true);
  }

  Future<void> updateAnnouncement(int id, Map<String, dynamic> data) async {
    final updatedItem = await _ds.updateAnnouncement(id, data);
    final updated = state.items
        .map((a) => a.id == id ? updatedItem : a)
        .toList();
    updated.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.createdAt.compareTo(a.createdAt);
    });
    state = state.copyWith(items: updated, clearError: true);
  }

  Future<void> deleteAnnouncement(int id) async {
    final prev = state.items;
    state = state.copyWith(
      items: state.items.where((a) => a.id != id).toList(),
    );
    try {
      await _ds.deleteAnnouncement(id);
    } catch (e) {
      state = state.copyWith(items: prev, error: e.toString());
      rethrow;
    }
  }
}

final announcementListProvider = AutoDisposeNotifierProvider<
    AnnouncementListNotifier, AnnouncementListState>(
  AnnouncementListNotifier.new,
);
