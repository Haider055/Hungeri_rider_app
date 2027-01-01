class RiderTotals {
  final int deliveriesToday;
  final num earningsToday;
  final double rating;
  final String currency;

  const RiderTotals({
    required this.deliveriesToday,
    required this.earningsToday,
    required this.rating,
    required this.currency,
  });

  factory RiderTotals.fromJson(Map<String, dynamic>? j) {
    if (j == null) {
      return const RiderTotals(
        deliveriesToday: 0,
        earningsToday: 0,
        rating: 0,
        currency: '',
      );
    }
    return RiderTotals(
      deliveriesToday: j['deliveries_today'] ?? 0,
      earningsToday: j['earnings_today'] ?? 0,
      rating: (j['rating'] ?? 0).toDouble(),
      currency: j['currency'] ?? '',
    );
  }
}

class UserModel {
  final String id;
  final String firstName;
  final String lastName;
  final String name;
  final String phone;
  final bool phoneVerified;
  final String? email;
  final bool emailVerified;
  final String role;
  final String status;
  final String? vehicleType;
  final String? vehiclePlate;
  final String? createdAt;
  final String? avatarUrl;
  final RiderTotals totals;

  const UserModel({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.name,
    required this.phone,
    required this.phoneVerified,
    this.email,
    required this.emailVerified,
    required this.role,
    required this.status,
    this.vehicleType,
    this.vehiclePlate,
    this.createdAt,
    this.avatarUrl,
    this.totals = const RiderTotals(
      deliveriesToday: 0,
      earningsToday: 0,
      rating: 0,
      currency: '',
    ),
  });

  bool get isActive => status == 'active';

  factory UserModel.fromJson(Map<String, dynamic> j) => UserModel(
    id: j['id'].toString(),
    firstName: j['first_name'] ?? '',
    lastName: j['last_name'] ?? '',
    name: j['name'] ?? '',
    phone: j['phone'] ?? '',
    phoneVerified: j['phone_verified'] == true,
    email: j['email'],
    emailVerified: j['email_verified'] == true,
    role: j['role'] ?? '',
    status: j['status'] ?? '',
    vehicleType: j['vehicle_type'],
    vehiclePlate: j['vehicle_plate'],
    createdAt: j['created_at'],
    avatarUrl: j['avatar_url'],
    totals: RiderTotals.fromJson(j['totals'] as Map<String, dynamic>?),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'first_name': firstName,
    'last_name': lastName,
    'name': name,
    'phone': phone,
    'phone_verified': phoneVerified,
    'email': email,
    'email_verified': emailVerified,
    'role': role,
    'status': status,
    'vehicle_type': vehicleType,
    'vehicle_plate': vehiclePlate,
    'created_at': createdAt,
    'avatar_url': avatarUrl,
  };
}
