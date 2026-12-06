import '../../models/models.dart';

/// مستودع المبادرات وسجل حضورها المستقل وترتيبها بالحضور.
abstract class InitiativesRepository {
  List<Initiative> getInitiatives({
    String? mosqueId,
    String? sheikhId,
    bool activeOnly = false,
  });

  List<Initiative> getInitiativesForStudent(
    Student student, {
    bool activeOnly = false,
  });

  Initiative? getInitiativeById(String id);

  List<Student> getStudentsForInitiative(Initiative initiative);

  Initiative addInitiative({
    required String mosqueId,
    required String name,
    String? description,
    bool isOpenEnded = true,
    DateTime? startDate,
    DateTime? endDate,
    List<int> daysOfWeek = Initiative.allWeekdays,
    String timingType = 'prayer_linked',
    String? prayerName = 'fajr',
    String prayerRelation = 'at',
    String? customStartTime,
    String? customEndTime,
    List<String> sheikhIds = const [],
    List<String> halaqaIds = const [],
    List<String> studentIds = const [],
    bool enableAttendancePoints = false,
    int presentPoints = 5,
    int latePoints = 2,
    int absentPoints = 0,
  });

  void updateInitiative(Initiative initiative);

  void toggleInitiativeActive(String initiativeId, bool isActive);

  void deleteInitiative(String initiativeId);

  List<InitiativeAttendanceRecord> getInitiativeAttendanceForDate(
    String initiativeId,
    String sessionDate,
  );

  void recordInitiativeAttendance({
    required String initiativeId,
    required String studentId,
    required String sessionDate,
    required String status,
    String? recordedBy,
    String? notes,
  });

  void clearInitiativeAttendance({
    required String initiativeId,
    required String studentId,
    required String sessionDate,
    String? recordedBy,
  });

  Map<String, dynamic> getStudentInitiativeSummary(
    String studentId,
    String initiativeId, {
    DateTime? now,
  });

  List<Map<String, dynamic>> getInitiativeRankings({
    required String initiativeId,
    String? halaqaId,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? now,
  });
}
