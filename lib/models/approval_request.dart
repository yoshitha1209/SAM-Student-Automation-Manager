import 'package:cloud_firestore/cloud_firestore.dart';

enum RequestType {
  medicalLeave,
  od,
  internship,
  projectPass,
  hostelWithdrawal,
  others,
}

enum RequestStatus { submitted, approved, rejected }

extension RequestTypeX on RequestType {
  String get key {
    switch (this) {
      case RequestType.medicalLeave:
        return 'medical_leave';
      case RequestType.od:
        return 'od';
      case RequestType.internship:
        return 'internship';
      case RequestType.projectPass:
        return 'project_pass';
      case RequestType.hostelWithdrawal:
        return 'hostel_withdrawal';
      case RequestType.others:
        return 'others';
    }
  }

  String get label {
    switch (this) {
      case RequestType.medicalLeave:
        return 'Medical Leave';
      case RequestType.od:
        return 'OD';
      case RequestType.internship:
        return 'Internship';
      case RequestType.projectPass:
        return 'Project Pass';
      case RequestType.hostelWithdrawal:
        return 'Hostel Withdrawal';
      case RequestType.others:
        return 'Others';
    }
  }

  static RequestType fromKey(String raw) {
    final key = raw.toLowerCase();
    for (final type in RequestType.values) {
      if (type.key == key) return type;
    }
    return RequestType.others;
  }
}

extension RequestStatusX on RequestStatus {
  String get key {
    switch (this) {
      case RequestStatus.submitted:
        return 'submitted';
      case RequestStatus.approved:
        return 'approved';
      case RequestStatus.rejected:
        return 'rejected';
    }
  }

  String get label {
    switch (this) {
      case RequestStatus.submitted:
        return 'Submitted';
      case RequestStatus.approved:
        return 'Approved';
      case RequestStatus.rejected:
        return 'Rejected';
    }
  }

  static RequestStatus fromKey(String raw) {
    final key = raw.toLowerCase();
    for (final status in RequestStatus.values) {
      if (status.key == key) return status;
    }
    return RequestStatus.submitted;
  }
}

class ApprovalDocument {
  const ApprovalDocument({
    required this.docType,
    required this.originalFileName,
    required this.storedFileName,
    required this.uploadedAt,
    this.base64Data = '',
  });

  final String docType;
  final String originalFileName;
  /// Renamed file: admissionNo_DocumentType.pdf
  final String storedFileName;
  /// Base64-encoded PDF bytes (stored in Firestore — no Storage needed).
  final String base64Data;
  final DateTime uploadedAt;

  Map<String, dynamic> toMap() => {
        'docType': docType,
        'originalFileName': originalFileName,
        'storedFileName': storedFileName,
        'base64Data': base64Data,
        'uploadedAt': Timestamp.fromDate(uploadedAt),
      };

  factory ApprovalDocument.fromMap(Map<String, dynamic> map) => ApprovalDocument(
        docType: (map['docType'] as String?) ?? 'Others',
        originalFileName: (map['originalFileName'] as String?) ?? '',
        storedFileName: (map['storedFileName'] as String?) ?? '',
        base64Data: (map['base64Data'] as String?) ?? '',
        uploadedAt: (map['uploadedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      );
}

class ApprovalRequest {
  const ApprovalRequest({
    required this.id,
    required this.studentEmail,
    required this.studentName,
    required this.phoneNumber,
    required this.admissionNo,
    required this.facultyId,
    required this.type,
    required this.status,
    required this.commentsByFA,
    required this.submittedAt,
    required this.updatedAt,
    required this.version,
    required this.isResubmission,
    required this.parentRequestId,
    required this.details,
    required this.facultyOnly,
    required this.documents,
  });

  final String id;
  final String studentEmail;
  final String studentName;
  final String phoneNumber;
  final String admissionNo;
  final String facultyId;
  final RequestType type;
  final RequestStatus status;
  final String commentsByFA;
  final DateTime submittedAt;
  final DateTime updatedAt;
  final int version;
  final bool isResubmission;
  final String? parentRequestId;
  final Map<String, dynamic> details;
  final Map<String, dynamic> facultyOnly;
  final List<ApprovalDocument> documents;

  factory ApprovalRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final rawDocs = data['documents'];
    final docs = rawDocs is List
        ? rawDocs.whereType<Map<String, dynamic>>().map(ApprovalDocument.fromMap).toList()
        : <ApprovalDocument>[];

    return ApprovalRequest(
      id: doc.id,
      studentEmail: (data['studentEmail'] as String?) ?? '',
      studentName: (data['studentName'] as String?) ?? '',
      phoneNumber: (data['phoneNumber'] as String?) ?? '',
      admissionNo: (data['admissionNo'] as String?) ?? '',
      facultyId: (data['facultyId'] as String?) ?? '',
      type: RequestTypeX.fromKey((data['type'] as String?) ?? 'others'),
      status: RequestStatusX.fromKey((data['status'] as String?) ?? 'submitted'),
      commentsByFA: (data['commentsByFA'] as String?) ?? '',
      submittedAt: (data['submittedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      version: (data['version'] as num?)?.toInt() ?? 1,
      isResubmission: (data['isResubmission'] as bool?) ?? false,
      parentRequestId: data['parentRequestId'] as String?,
      details: (data['details'] as Map<String, dynamic>?) ?? <String, dynamic>{},
      facultyOnly: (data['facultyOnly'] as Map<String, dynamic>?) ?? <String, dynamic>{},
      documents: docs,
    );
  }
}

