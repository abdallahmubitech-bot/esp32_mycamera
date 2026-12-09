class CameraProfile {
  const CameraProfile({required this.name, required this.ip});

  final String name;
  final String ip;

  Map<String, dynamic> toJson() => {'name': name, 'ip': ip};

  factory CameraProfile.fromJson(Map<String, dynamic> json) => CameraProfile(
        name: json['name'] as String? ?? 'Camera',
        ip: json['ip'] as String? ?? '',
      );
}
