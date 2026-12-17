class CampusEvent {
  final int id;
  final String title;
  final String description;
  final String location;
  final String date; // YYYY-MM-DD
  final String timeStart; // HH:mm:ss
  final String timeEnd; // HH:mm:ss
  final String category;
  final String status;
  final int capacity;
  final int rsvpCount;
  final int seatsAvailable;
  final bool isFull;
  final bool isFree;
  final bool hasRsvped;
  final String? registrationDeadline;
  final String? contactEmail;
  final String? organizerName;

  const CampusEvent({
    required this.id,
    required this.title,
    required this.description,
    required this.location,
    required this.date,
    required this.timeStart,
    required this.timeEnd,
    required this.category,
    required this.status,
    required this.capacity,
    required this.rsvpCount,
    required this.seatsAvailable,
    required this.isFull,
    required this.isFree,
    required this.hasRsvped,
    this.registrationDeadline,
    this.contactEmail,
    this.organizerName,
  });

  bool get isDeadlinePassed {
    if (registrationDeadline == null || registrationDeadline!.isEmpty) {
      return false;
    }
    final parsed = DateTime.tryParse(registrationDeadline!);
    if (parsed == null) return false;
    final endOfDay = DateTime(parsed.year, parsed.month, parsed.day, 23, 59, 59);
    return DateTime.now().isAfter(endOfDay);
  }

  CampusEvent copyWith({
    int? rsvpCount,
    int? seatsAvailable,
    bool? isFull,
    bool? hasRsvped,
  }) =>
      CampusEvent(
        id: id,
        title: title,
        description: description,
        location: location,
        date: date,
        timeStart: timeStart,
        timeEnd: timeEnd,
        category: category,
        status: status,
        capacity: capacity,
        rsvpCount: rsvpCount ?? this.rsvpCount,
        seatsAvailable: seatsAvailable ?? this.seatsAvailable,
        isFull: isFull ?? this.isFull,
        isFree: isFree,
        hasRsvped: hasRsvped ?? this.hasRsvped,
        registrationDeadline: registrationDeadline,
        contactEmail: contactEmail,
        organizerName: organizerName,
      );

  static String _normalizeDateOnly(dynamic raw) {
    final str = (raw ?? '').toString();
    if (str.length >= 10) return str.substring(0, 10);
    return str;
  }

  factory CampusEvent.fromJson(Map<String, dynamic> json) {
    final org = json['organizer'] is Map
        ? Map<String, dynamic>.from(json['organizer'] as Map)
        : null;
    final capacity = (json['capacity'] as num?)?.toInt() ?? 0;
    final rsvpCount = (json['rsvp_count'] as num?)?.toInt() ?? 0;
    final seatsAvailable = (json['seats_available'] as num?)?.toInt() ??
        (capacity - rsvpCount).clamp(0, capacity);
    final rawDeadline = json['registration_deadline'];

    return CampusEvent(
      id: (json['id'] as num).toInt(),
      title: (json['title'] ?? '') as String,
      description: (json['description'] ?? '') as String,
      location: (json['location'] ?? '') as String,
      date: _normalizeDateOnly(json['date']),
      timeStart: (json['time_start'] ?? '08:00:00') as String,
      timeEnd: (json['time_end'] ?? '17:00:00') as String,
      category: (json['category'] ?? 'University Event') as String,
      status: (json['status'] ?? 'upcoming') as String,
      capacity: capacity,
      rsvpCount: rsvpCount,
      seatsAvailable: seatsAvailable,
      isFull: json['is_full'] == true || seatsAvailable <= 0,
      isFree: json['is_free'] != false && json['is_free'] != 0,
      hasRsvped: json['has_rsvped'] == true,
      registrationDeadline: rawDeadline != null && rawDeadline.toString().isNotEmpty
          ? _normalizeDateOnly(rawDeadline)
          : null,
      contactEmail: json['contact_email'] as String?,
      organizerName: org?['name'] as String?,
    );
  }
}
