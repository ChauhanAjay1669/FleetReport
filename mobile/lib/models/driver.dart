class Driver {
  const Driver({
    required this.id,
    required this.driverId,
    required this.name,
    this.phone,
    this.role = 'driver',
    this.status = 'APPROVED',
    this.rejectionReason,
    required this.active,
  });

  final String id;
  final String driverId;
  final String name;
  final String? phone;
  final String role;
  final String status;
  final String? rejectionReason;
  final bool active;

  bool get isAdmin => role == 'admin';
  bool get isPending => status == 'PENDING';

  factory Driver.fromJson(Map<String, dynamic> json) {
    return Driver(
      id: (json['id'] ?? '').toString(),
      driverId: (json['driverId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      phone: json['phone'] as String?,
      role: (json['role'] ?? 'driver').toString(),
      status: (json['status'] ?? 'APPROVED').toString(),
      rejectionReason: json['rejectionReason'] as String?,
      active: json['active'] as bool? ?? true,
    );
  }
}
