class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.dateKey,
    required this.status,
    this.checkInAt,
    this.checkOutAt,
    this.markedBy,
    this.note,
  });

  final String id;
  final String dateKey;
  final String status;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final String? markedBy;
  final String? note;

  bool get isPresent => status == 'PRESENT';
  bool get hasCheckedOut => checkOutAt != null;

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      dateKey: (json['dateKey'] ?? '').toString(),
      status: (json['status'] ?? 'NOT_CHECKED_IN').toString(),
      checkInAt: json['checkInAt'] != null
          ? DateTime.parse(json['checkInAt'] as String)
          : null,
      checkOutAt: json['checkOutAt'] != null
          ? DateTime.parse(json['checkOutAt'] as String)
          : null,
      markedBy: json['markedBy'] as String?,
      note: json['note'] as String?,
    );
  }
}
