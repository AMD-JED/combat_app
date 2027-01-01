/// Mirrors app/schemas/program.py.
class ProgramExercise {
  final String name;
  final int? sets;
  final String? reps;
  final int? restSeconds;
  final String? notes;
  final String? videoUrl;

  const ProgramExercise({
    required this.name,
    this.sets,
    this.reps,
    this.restSeconds,
    this.notes,
    this.videoUrl,
  });

  factory ProgramExercise.fromJson(Map<String, dynamic> j) => ProgramExercise(
        name: j['name'] as String,
        sets: (j['sets'] as num?)?.toInt(),
        reps: j['reps'] as String?,
        restSeconds: (j['rest_seconds'] as num?)?.toInt(),
        notes: j['notes'] as String?,
        videoUrl: j['video_url'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'sets': sets,
        'reps': reps,
        'rest_seconds': restSeconds,
        'notes': notes,
        'video_url': videoUrl,
      };
}

class ProgramDay {
  final int id;
  final int week;
  final int day;
  final String? title;
  final List<ProgramExercise> exercises;
  final bool completed;

  const ProgramDay({
    required this.id,
    required this.week,
    required this.day,
    required this.exercises,
    this.title,
    this.completed = false,
  });

  factory ProgramDay.fromJson(Map<String, dynamic> j) => ProgramDay(
        id: j['id'] as int,
        week: j['week_number'] as int,
        day: j['day_number'] as int,
        title: j['title'] as String?,
        completed: j['completed'] as bool? ?? false,
        exercises: (j['exercises'] as List)
            .map((e) => ProgramExercise.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// Both the list item and the detail; `days` is empty in lists.
class Program {
  final int id;
  final int coachId;
  final String coachName;
  final String title;
  final String? description;
  final bool isPublished;
  final int weeks;
  final int daysCount;
  final int completedCount;
  final bool isEnrolled;
  final int enrolledCount;
  final List<ProgramDay> days;

  const Program({
    required this.id,
    required this.coachId,
    required this.coachName,
    required this.title,
    required this.isPublished,
    required this.weeks,
    required this.daysCount,
    required this.completedCount,
    required this.isEnrolled,
    required this.enrolledCount,
    this.description,
    this.days = const [],
  });

  double get progress => daysCount == 0 ? 0 : completedCount / daysCount;

  factory Program.fromJson(Map<String, dynamic> j) => Program(
        id: j['id'] as int,
        coachId: j['coach_id'] as int,
        coachName: j['coach_name'] as String,
        title: j['title'] as String,
        description: j['description'] as String?,
        isPublished: j['is_published'] as bool,
        weeks: j['weeks'] as int,
        daysCount: j['days_count'] as int,
        completedCount: j['completed_count'] as int,
        isEnrolled: j['is_enrolled'] as bool,
        enrolledCount: j['enrolled_count'] as int,
        days: ((j['days'] as List?) ?? const [])
            .map((e) => ProgramDay.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
