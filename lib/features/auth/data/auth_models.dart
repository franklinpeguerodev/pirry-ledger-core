class MeResponse {
  const MeResponse({required this.name, required this.email, required this.role});

  factory MeResponse.fromJson(Map<String, dynamic> json) => MeResponse(
        name: json['name'] as String? ?? '',
        email: json['email'] as String? ?? '',
        role: json['role'] as String? ?? '',
      );

  final String name;
  final String email;
  final String role;
}