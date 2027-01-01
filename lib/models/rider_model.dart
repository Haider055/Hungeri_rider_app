class RiderDocument {
  /// licence_front, licence_back or character_certificate.
  final String type;
  final String fileName;
  const RiderDocument({required this.type, required this.fileName});
}

/// The rider's work profile and signup state (GET /rider/me). The person is
/// in UserModel.
class RiderModel {
  final String vehicleType;
  final String vehicleNumber;
  final String cnic;

  /// incomplete, pending, approved or rejected.
  final String approvalStatus;
  final String approvalLabel;
  final String approvalMessage;
  final bool canWork;

  /// Details and documents can be changed: before sending, or sent back.
  final bool canEdit;
  final String? rejectionReason;

  /// What is still needed before it can be sent, in words.
  final List<String> missing;
  final List<RiderDocument> documents;

  const RiderModel({
    required this.vehicleType,
    required this.vehicleNumber,
    required this.cnic,
    required this.approvalStatus,
    required this.approvalLabel,
    required this.approvalMessage,
    required this.canWork,
    required this.canEdit,
    this.rejectionReason,
    this.missing = const [],
    this.documents = const [],
  });

  factory RiderModel.fromJson(Map<String, dynamic> j) {
    final approval = j['approval'] is Map ? j['approval'] as Map : const {};
    return RiderModel(
      vehicleType: j['vehicle_type'] ?? 'motorbike',
      vehicleNumber: j['vehicle_number'] ?? '',
      cnic: j['cnic'] ?? '',
      approvalStatus: approval['status'] ?? '',
      approvalLabel: approval['label'] ?? '',
      approvalMessage: approval['message'] ?? '',
      canWork: approval['can_work'] == true,
      canEdit: approval['can_edit'] == true,
      rejectionReason: approval['rejection_reason'],
      missing: [for (final m in approval['missing'] as List? ?? []) '$m'],
      documents: [
        for (final d in j['documents'] as List? ?? [])
          RiderDocument(type: d['type'] ?? '', fileName: d['file_name'] ?? ''),
      ],
    );
  }

  RiderDocument? document(String type) {
    for (final d in documents) {
      if (d.type == type) return d;
    }
    return null;
  }
}
