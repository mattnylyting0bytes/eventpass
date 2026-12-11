enum IncidentCategory {
  unauthorizedAccess('unauthorized_access', 'Unauthorized access'),
  suspiciousActivity('suspicious_activity', 'Suspicious activity'),
  fakeGps('fake_gps', 'Fake GPS / location spoofing'),
  other('other', 'Other security concern');

  const IncidentCategory(this.wireValue, this.label);
  final String wireValue;
  final String label;

  static IncidentCategory fromWire(String raw) => switch (raw) {
        'unauthorized_access' => IncidentCategory.unauthorizedAccess,
        'suspicious_activity' => IncidentCategory.suspiciousActivity,
        'fake_gps' => IncidentCategory.fakeGps,
        'other' => IncidentCategory.other,
        _ => throw FormatException('Unknown incident category: $raw'),
      };
}

enum IncidentStatus {
  open('open', 'Open'),
  reviewed('reviewed', 'Reviewed'),
  resolved('resolved', 'Resolved');

  const IncidentStatus(this.wireValue, this.label);
  final String wireValue;
  final String label;

  static IncidentStatus fromWire(String raw) => switch (raw) {
        'open' => IncidentStatus.open,
        'reviewed' => IncidentStatus.reviewed,
        'resolved' => IncidentStatus.resolved,
        _ => throw FormatException('Unknown incident status: $raw'),
      };
}

class SecurityIncident {
  const SecurityIncident({
    required this.id,
    required this.reporterUid,
    required this.reporterEmail,
    required this.category,
    required this.description,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String reporterUid;
  final String reporterEmail;
  final IncidentCategory category;
  final String description;
  final IncidentStatus status;
  final DateTime createdAt;

  static String validateDescription(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Please describe the security concern.');
    }
    if (trimmed.length > 500) {
      throw const FormatException(
        'Description must be at most 500 characters.',
      );
    }
    return trimmed;
  }

  Map<String, Object?> toMap() => {
        'reporterUid': reporterUid,
        'reporterEmail': reporterEmail,
        'category': category.wireValue,
        'description': description,
        'status': status.wireValue,
        'createdAt': createdAt.toUtc(),
      };

  static SecurityIncident fromMap(String id, Map<String, Object?> data) {
    final reporterUid = data['reporterUid'];
    final reporterEmail = data['reporterEmail'];
    final categoryRaw = data['category'];
    final description = data['description'];
    final statusRaw = data['status'];
    final createdAt = data['createdAt'];

    if (reporterUid is! String || reporterUid.isEmpty) {
      throw const FormatException('reporterUid must be a non-empty String');
    }
    if (reporterEmail is! String) {
      throw const FormatException('reporterEmail must be a String');
    }
    if (categoryRaw is! String) {
      throw const FormatException('category must be a String');
    }
    if (description is! String || description.trim().isEmpty) {
      throw const FormatException('description must be a non-empty String');
    }
    if (statusRaw is! String) {
      throw const FormatException('status must be a String');
    }
    if (createdAt is! DateTime) {
      throw const FormatException('createdAt must be a DateTime');
    }

    return SecurityIncident(
      id: id,
      reporterUid: reporterUid,
      reporterEmail: reporterEmail,
      category: IncidentCategory.fromWire(categoryRaw),
      description: description,
      status: IncidentStatus.fromWire(statusRaw),
      createdAt: createdAt,
    );
  }
}

abstract class IncidentRepository {
  Future<void> submit(SecurityIncident incident);
  Future<List<SecurityIncident>> listAll();
  Future<void> updateStatus(String id, IncidentStatus status);
}
