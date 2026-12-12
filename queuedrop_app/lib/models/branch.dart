import 'json_helpers.dart';


class Branch {
  const Branch({
    required this.branchId,
    required this.name,
    this.joinCode = '',
  });

  final String branchId;
  final String name;
  final String joinCode;

  factory Branch.fromJson(Map<String, dynamic> raw) {
    final json = unwrap(raw, 'branch');
    return Branch(
      branchId: asString(json['branchId']) ?? asString(json['id']) ?? '',
      name: asString(json['branchName']) ?? asString(json['name']) ?? 'Branch',
      joinCode: _readJoinCode(json['joinCode']),
    );
  }

 
  static String _readJoinCode(dynamic value) {
    if (value is num) return value.toInt().toString().padLeft(6, '0');
    return asString(value) ?? '';
  }

  bool get hasValidJoinCode => RegExp(r'^\d{6}$').hasMatch(joinCode);
}
