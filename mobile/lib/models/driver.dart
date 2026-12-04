class Driver {
  const Driver({
    required this.id,
    required this.driverId,
    required this.name,
    required this.active,
  });

  final String id;
  final String driverId;
  final String name;
  final bool active;

  factory Driver.fromJson(Map<String, dynamic> json) {
    return Driver(
      id: (json['id'] ?? '').toString(),
      driverId: (json['driverId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      active: json['active'] as bool? ?? true,
    );
  }
}
