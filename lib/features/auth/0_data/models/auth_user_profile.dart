class AuthUserProfile {
  const AuthUserProfile({
    required this.id,
    required this.email,
    required this.firstName,
    required this.middleName,
    required this.lastName,
  });

  final String id;
  final String? email;
  final String? firstName;
  final String? middleName;
  final String? lastName;

  bool get hasRequiredName =>
      (firstName?.trim().isNotEmpty ?? false) &&
      (lastName?.trim().isNotEmpty ?? false);

  String get displayName {
    final List<String> parts = <String>[
      if (firstName?.trim().isNotEmpty ?? false) firstName!.trim(),
      if (middleName?.trim().isNotEmpty ?? false) middleName!.trim(),
      if (lastName?.trim().isNotEmpty ?? false) lastName!.trim(),
    ];

    return parts.isEmpty ? 'Complete profile' : parts.join(' ');
  }

  String get initials {
    final String firstInitial = firstName?.trim().isNotEmpty ?? false
        ? firstName!.trim()[0]
        : 'U';
    final String lastInitial = lastName?.trim().isNotEmpty ?? false
        ? lastName!.trim()[0]
        : '';
    return '$firstInitial$lastInitial'.toUpperCase();
  }

  factory AuthUserProfile.fromMap(Map<String, dynamic> map) {
    return AuthUserProfile(
      id: map['id'] as String,
      email: map['email'] as String?,
      firstName: map['first_name'] as String?,
      middleName: map['middle_name'] as String?,
      lastName: map['last_name'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'email': email,
      'first_name': firstName,
      'middle_name': middleName,
      'last_name': lastName,
    };
  }
}
