class Trip {
  const Trip({
    required this.id,
    required this.driverId,
    required this.driverCode,
    required this.driverName,
    required this.vehicleId,
    required this.vehicleRegistration,
    required this.vehicleName,
    required this.destination,
    required this.expectedReturnAt,
    required this.exitAt,
    required this.exitPhotoUrl,
    this.exitKm,
    this.exitFuelReading,
    this.exitReadingVerified = false,
    this.entryAt,
    this.entryPhotoUrl,
    this.entryKm,
    this.entryFuelReading,
    this.entryReadingVerified = false,
    this.distanceKm,
    required this.status,
  });

  final String id;
  final String driverId;
  final String driverCode;
  final String driverName;
  final String vehicleId;
  final String vehicleRegistration;
  final String vehicleName;
  final String destination;
  final DateTime expectedReturnAt;
  final DateTime exitAt;
  final String exitPhotoUrl;
  final double? exitKm;
  final String? exitFuelReading;
  final bool exitReadingVerified;
  final DateTime? entryAt;
  final String? entryPhotoUrl;
  final double? entryKm;
  final String? entryFuelReading;
  final bool entryReadingVerified;
  final double? distanceKm;
  final String status;

  bool get isOut => status == 'OUT';
  bool get isCompleted => status == 'COMPLETED';

  factory Trip.fromJson(Map<String, dynamic> json) {
    final driver = json['driver'] as Map<String, dynamic>? ?? const {};
    final vehicle = json['vehicle'] as Map<String, dynamic>? ?? const {};

    return Trip(
      id: (json['id'] ?? '').toString(),
      driverId: (driver['id'] ?? '').toString(),
      driverCode: (driver['driverId'] ?? '').toString(),
      driverName: (driver['name'] ?? '').toString(),
      vehicleId: (vehicle['id'] ?? '').toString(),
      vehicleRegistration: (vehicle['registrationNumber'] ?? '').toString(),
      vehicleName: (vehicle['vehicleName'] ?? '').toString(),
      destination: (json['destination'] ?? '').toString(),
      expectedReturnAt: DateTime.parse(json['expectedReturnAt'] as String),
      exitAt: DateTime.parse(json['exitAt'] as String),
      exitPhotoUrl: (json['exitPhotoUrl'] ?? '').toString(),
      exitKm: (json['exitKm'] as num?)?.toDouble(),
      exitFuelReading: json['exitFuelReading'] as String?,
      exitReadingVerified: json['exitReadingVerified'] as bool? ?? false,
      entryAt: json['entryAt'] != null
          ? DateTime.parse(json['entryAt'] as String)
          : null,
      entryPhotoUrl: json['entryPhotoUrl'] as String?,
      entryKm: (json['entryKm'] as num?)?.toDouble(),
      entryFuelReading: json['entryFuelReading'] as String?,
      entryReadingVerified: json['entryReadingVerified'] as bool? ?? false,
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      status: (json['status'] ?? 'OUT').toString(),
    );
  }
}
