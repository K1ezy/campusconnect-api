class ScheduleData {
  final Map<String, dynamic> student;
  final List<DaySchedule> weeklySchedule;
  final Map<String, dynamic> summary;

  const ScheduleData({
    required this.student,
    required this.weeklySchedule,
    required this.summary,
  });

  factory ScheduleData.fromJson(Map<String, dynamic> json) => ScheduleData(
        student: Map<String, dynamic>.from(json['student'] as Map),
        weeklySchedule: (json['weekly_schedule'] as List)
            .map((d) => DaySchedule.fromJson(Map<String, dynamic>.from(d as Map)))
            .toList(),
        summary: Map<String, dynamic>.from(json['summary'] as Map),
      );
}

class DaySchedule {
  final String day;
  final List<Map<String, dynamic>> classes;

  const DaySchedule({required this.day, required this.classes});

  factory DaySchedule.fromJson(Map<String, dynamic> json) => DaySchedule(
        day: json['day'] as String,
        classes: (json['classes'] as List)
            .map((c) => Map<String, dynamic>.from(c as Map))
            .toList(),
      );
}
