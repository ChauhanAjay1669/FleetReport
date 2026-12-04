class Vehicle {
  const Vehicle({
    required this.id,
    required this.registrationNumber,
    required this.vehicleName,
    required this.active,
  });

  final String id;
  final String registrationNumber;
  final String vehicleName;
  final bool active;

  factory Vehicle.fromJson(Map<String, dynamic> json) {
    return Vehicle(
      id: (json['id'] ?? '').toString(),
      registrationNumber: (json['registrationNumber'] ?? '').toString(),
      vehicleName: (json['vehicleName'] ?? '').toString(),
      active: json['active'] as bool? ?? true,
    );
  }
}
