import '../core/utils/wall_clock.dart';

/// سجل حضور طالب واحد في مبادرة محددة في يوم محدد (`YYYY-MM-DD`).
///
/// معزول تماماً عن جدول `attendance` الخاص بالدوام العادي للحلقة.
class InitiativeAttendanceRecord {
  final String id;
  final String mosqueId;
  final String initiativeId;
  final String studentId;
  final String? halaqaId;
  final String sessionDate; // 'YYYY-MM-DD'
  final String status; // 'present', 'late', 'absent', 'excused'
  final int pointsEarned;
  final String? notes;
  final String? recordedBy;
  final DateTime createdAt;

  InitiativeAttendanceRecord({
    required this.id,
    required this.mosqueId,
    required this.initiativeId,
    required this.studentId,
    this.halaqaId,
    required this.sessionDate,
    required this.status,
    this.pointsEarned = 0,
    this.notes,
    this.recordedBy,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory InitiativeAttendanceRecord.fromJson(Map<String, dynamic> json) {
    return InitiativeAttendanceRecord(
      id: json['id']?.toString() ?? '',
      mosqueId: json['mosque_id']?.toString() ?? json['mosqueId']?.toString() ?? '',
      initiativeId: json['initiative_id']?.toString() ?? json['initiativeId']?.toString() ?? '',
      studentId: json['student_id']?.toString() ?? json['studentId']?.toString() ?? '',
      halaqaId: json['halaqa_id']?.toString() ?? json['halaqaId']?.toString(),
      sessionDate: json['session_date']?.toString() ?? json['sessionDate']?.toString() ?? '',
      status: json['status']?.toString() ?? 'present',
      pointsEarned: json['points_earned'] is int
          ? json['points_earned'] as int
          : int.tryParse((json['points_earned'] ?? json['pointsEarned'] ?? 0).toString()) ?? 0,
      notes: json['notes']?.toString(),
      recordedBy: json['recorded_by']?.toString() ?? json['recordedBy']?.toString(),
      createdAt: parseWallClock(json['created_at'] ?? json['createdAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'mosque_id': mosqueId,
        'initiative_id': initiativeId,
        'student_id': studentId,
        'halaqa_id': halaqaId,
        'session_date': sessionDate,
        'status': status,
        'points_earned': pointsEarned,
        'notes': notes,
        'recorded_by': recordedBy,
        'created_at': createdAt.toIso8601String(),
      };
}
