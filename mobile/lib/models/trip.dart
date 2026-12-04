class TripAttachment {
  const TripAttachment({
    required this.label,
    required this.photoUrl,
    this.refuelLiters,
    this.amountRs,
  });

  final String label;
  final String photoUrl;
  final double? refuelLiters;
  final double? amountRs;

  factory TripAttachment.fromJson(Map<String, dynamic> json) {
    return TripAttachment(
      label: (json['label'] ?? 'Slip').toString(),
      photoUrl: (json['photoUrl'] ?? '').toString(),
      refuelLiters: (json['refuelLiters'] as num?)?.toDouble(),
      amountRs: (json['amountRs'] as num?)?.toDouble(),
    );
  }
}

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
    this.destinations = const [],
    this.expectedReturnAt,
    required this.exitAt,
    required this.exitPhotoUrl,
    this.exitKm,
    this.exitFuelReading,
    this.startFuelLiters,
    this.exitReadingVerified = false,
    this.entryAt,
    this.entryPhotoUrl,
    this.entryKm,
    this.entryFuelReading,
    this.endFuelLiters,
    this.suggestedAverage,
    this.manualAverage,
    this.attachments = const [],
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
  final List<String> destinations;
  final DateTime? expectedReturnAt;
  final DateTime exitAt;
  final String exitPhotoUrl;
  final double? exitKm;
  final String? exitFuelReading;
  final double? startFuelLiters;
  final bool exitReadingVerified;
  final DateTime? entryAt;
  final String? entryPhotoUrl;
  final double? entryKm;
  final String? entryFuelReading;
  final double? endFuelLiters;
  final double? suggestedAverage;
  final double? manualAverage;
  final List<TripAttachment> attachments;
  final bool entryReadingVerified;
  final double? distanceKm;
  final String status;

  bool get isOut => status == 'OUT';
  bool get isCompleted => status == 'COMPLETED';

  List<String> get routeStops =>
      destinations.isNotEmpty ? destinations : [destination];

  factory Trip.fromJson(Map<String, dynamic> json) {
    final driver = json['driver'] as Map<String, dynamic>? ?? const {};
    final vehicle = json['vehicle'] as Map<String, dynamic>? ?? const {};
    final rawStops = json['destinations'] as List<dynamic>? ?? const [];
    final rawAttachments = json['attachments'] as List<dynamic>? ?? const [];

    return Trip(
      id: (json['id'] ?? '').toString(),
      driverId: (driver['id'] ?? '').toString(),
      driverCode: (driver['driverId'] ?? '').toString(),
      driverName: (driver['name'] ?? '').toString(),
      vehicleId: (vehicle['id'] ?? '').toString(),
      vehicleRegistration: (vehicle['registrationNumber'] ?? '').toString(),
      vehicleName: (vehicle['vehicleName'] ?? '').toString(),
      destination: (json['destination'] ?? '').toString(),
      destinations: rawStops.map((e) => e.toString()).toList(),
      expectedReturnAt: json['expectedReturnAt'] != null
          ? DateTime.parse(json['expectedReturnAt'] as String)
          : null,
      exitAt: DateTime.parse(json['exitAt'] as String),
      exitPhotoUrl: (json['exitPhotoUrl'] ?? '').toString(),
      exitKm: (json['exitKm'] as num?)?.toDouble(),
      exitFuelReading: json['exitFuelReading'] as String?,
      startFuelLiters: (json['startFuelLiters'] as num?)?.toDouble(),
      exitReadingVerified: json['exitReadingVerified'] as bool? ?? false,
      entryAt: json['entryAt'] != null
          ? DateTime.parse(json['entryAt'] as String)
          : null,
      entryPhotoUrl: json['entryPhotoUrl'] as String?,
      entryKm: (json['entryKm'] as num?)?.toDouble(),
      entryFuelReading: json['entryFuelReading'] as String?,
      endFuelLiters: (json['endFuelLiters'] as num?)?.toDouble(),
      suggestedAverage: (json['suggestedAverage'] as num?)?.toDouble(),
      manualAverage: (json['manualAverage'] as num?)?.toDouble(),
      attachments: rawAttachments
          .map((e) => TripAttachment.fromJson(e as Map<String, dynamic>))
          .toList(),
      entryReadingVerified: json['entryReadingVerified'] as bool? ?? false,
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      status: (json['status'] ?? 'OUT').toString(),
    );
  }
}
