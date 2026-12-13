class AppUser {
  String name;
  String email;
  String phone;
  String password; // For demo only. Use hashed auth (Firebase Auth) in production.
  bool isAdmin;

  AppUser({
    required this.name,
    required this.email,
    required this.phone,
    required this.password,
    this.isAdmin = false,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'email': email,
        'phone': phone,
        'password': password,
        'isAdmin': isAdmin,
      };

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        name: json['name'],
        email: json['email'],
        phone: json['phone'],
        password: json['password'],
        isAdmin: json['isAdmin'] ?? false,
      );
}

class EmergencyContact {
  String id;
  String name;
  String phone;
  String relation;

  EmergencyContact({
    required this.id,
    required this.name,
    required this.phone,
    required this.relation,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'relation': relation,
      };

  factory EmergencyContact.fromJson(Map<String, dynamic> json) =>
      EmergencyContact(
        id: json['id'],
        name: json['name'],
        phone: json['phone'],
        relation: json['relation'],
      );
}

class SosAlertLog {
  final String userName;
  final DateTime time;
  final double latitude;
  final double longitude;
  final String status;

  SosAlertLog({
    required this.userName,
    required this.time,
    required this.latitude,
    required this.longitude,
    this.status = 'Sent',
  });
}

class EmergencyPlace {
  final String name;
  final String type; // Police Station / Hospital / Safe Place
  final double latitude;
  final double longitude;
  final double distanceKm;
  final String? phone;

  EmergencyPlace({
    required this.name,
    required this.type,
    required this.latitude,
    required this.longitude,
    required this.distanceKm,
    this.phone,
  });
}
