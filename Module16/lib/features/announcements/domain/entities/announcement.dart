class CampusAnnouncement {
  final int id;
  final String title;
  final String body;
  final String category;
  final String priority;
  final bool isPinned;
  final DateTime? expiresAt;
  final String? authorName;
  final DateTime createdAt;

  const CampusAnnouncement({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.priority,
    required this.isPinned,
    this.expiresAt,
    this.authorName,
    required this.createdAt,
  });

  factory CampusAnnouncement.fromJson(Map<String, dynamic> json) {
    final userMap = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'] as Map)
        : null;
    final rawExpires = json['expires_at'] as String?;
    final rawCreated = json['created_at'] as String?;

    return CampusAnnouncement(
      id: (json['id'] as num).toInt(),
      title: (json['title'] ?? '') as String,
      body: (json['body'] ?? '') as String,
      category: (json['category'] ?? 'General') as String,
      priority: ((json['priority'] ?? 'medium') as String).toLowerCase(),
      isPinned: json['is_pinned'] == true || json['is_pinned'] == 1,
      expiresAt: rawExpires != null && rawExpires.isNotEmpty
          ? DateTime.tryParse(rawExpires.replaceFirst(' ', 'T'))
          : null,
      authorName: userMap?['name'] as String?,
      createdAt: rawCreated != null && rawCreated.isNotEmpty
          ? (DateTime.tryParse(rawCreated.replaceFirst(' ', 'T')) ??
              DateTime.now())
          : DateTime.now(),
    );
  }
}
