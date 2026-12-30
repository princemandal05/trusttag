import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/trusttag_models.dart';

/// Pure mappers + role-scoped Firestore read repository aligned with
/// `firestore.rules` and `firestore.indexes.json`. All writes go strictly
/// through `TrustTagApiClient` (never directly to protected collections).
class FirestoreMappers {
  const FirestoreMappers._();

  static DateTime parseDateTime(Object? raw, {DateTime? fallback}) {
    if (raw is Timestamp) return raw.toDate().toUtc();
    if (raw is DateTime) return raw.toUtc();
    if (raw is String && raw.isNotEmpty) {
      return DateTime.tryParse(raw)?.toUtc() ??
          fallback ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    }
    return fallback ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  static VerificationLevel parseVerificationLevel(Object? raw) {
    switch (raw) {
      case 'brand_verified':
        return VerificationLevel.brandVerified;
      case 'retailer_issued':
        return VerificationLevel.retailerIssued;
      default:
        return VerificationLevel.customerUploaded;
    }
  }

  static StoredWarrantyStatus parseWarrantyStatus(Object? raw) {
    switch (raw) {
      case 'expired':
        return StoredWarrantyStatus.expired;
      case 'void':
        return StoredWarrantyStatus.voided;
      default:
        return StoredWarrantyStatus.active;
    }
  }

  static ClaimStatus parseClaimStatus(Object? raw) {
    switch (raw) {
      case 'in_review':
        return ClaimStatus.inReview;
      case 'more_info_needed':
        return ClaimStatus.moreInfoNeeded;
      case 'approved_by_manufacturer':
        return ClaimStatus.approvedByManufacturer;
      case 'declined_by_manufacturer':
        return ClaimStatus.declinedByManufacturer;
      case 'closed':
        return ClaimStatus.closed;
      default:
        return ClaimStatus.submitted;
    }
  }

  static ClaimCategory parseClaimCategory(Object? raw) {
    switch (raw) {
      case 'manufacturing_defect':
        return ClaimCategory.manufacturingDefect;
      case 'accidental_damage':
        return ClaimCategory.accidentalDamage;
      case 'installation_issue':
        return ClaimCategory.installationIssue;
      case 'wear_and_tear':
        return ClaimCategory.wearAndTear;
      default:
        return ClaimCategory.outOfScope;
    }
  }

  static BusinessStatus parseBusinessStatus(Object? raw) {
    switch (raw) {
      case 'verified':
        return BusinessStatus.verified;
      case 'rejected':
        return BusinessStatus.rejected;
      case 'suspended':
        return BusinessStatus.suspended;
      default:
        return BusinessStatus.pending;
    }
  }

  static AuthorisationStatus parseAuthorisationStatus(Object? raw) {
    switch (raw) {
      case 'invited':
        return AuthorisationStatus.invited;
      case 'approved':
        return AuthorisationStatus.approved;
      case 'rejected':
        return AuthorisationStatus.rejected;
      case 'revoked':
        return AuthorisationStatus.revoked;
      default:
        return AuthorisationStatus.requested;
    }
  }

  static String maskPhone(Object? raw) {
    final s = raw?.toString() ?? '';
    if (s.length < 4) return s;
    final tail = s.substring(s.length - 4);
    return '+91 ******$tail';
  }

  static WarrantyRecord warrantyFromMap(String id, Map<String, Object?> data) {
    final snapshot =
        (data['productSnapshot'] as Map?)?.cast<String, Object?>() ?? const {};
    final rawHistory = (data['history'] as List?) ?? const [];
    final history = rawHistory.whereType<Map>().map((entry) {
      final m = entry.cast<String, Object?>();
      return WarrantyHistoryEvent(
        type: (m['type'] ?? 'event').toString(),
        at: parseDateTime(m['at']),
        detail: (m['note'] ?? m['toExpiresOn'] ?? m['byUid'] ?? '').toString(),
      );
    }).toList();

    return WarrantyRecord(
      id: id,
      manufacturerId: (data['manufacturerId'] ?? '').toString(),
      retailerId: (data['retailerId'] ?? '').toString(),
      retailerName: (data['retailerName'] ?? '').toString(),
      brand: (snapshot['brand'] ?? data['brand'] ?? '').toString(),
      model: (snapshot['model'] ?? data['model'] ?? '').toString(),
      category: (snapshot['category'] ?? data['category'] ?? 'other').toString(),
      serialDisplay:
          (data['serialDisplay'] ?? data['serialNumber'] ?? '').toString(),
      customerPhoneMasked: maskPhone(data['customerPhone']),
      purchaseOn: (data['purchaseOn'] ?? '').toString(),
      warrantyMonths: (data['warrantyMonths'] as num?)?.toInt() ?? 12,
      expiresOn: (data['expiresOn'] ?? '').toString(),
      status: parseWarrantyStatus(data['status']),
      verificationLevel: parseVerificationLevel(data['verificationLevel']),
      policyId: (data['policyId'] ?? '').toString(),
      qrToken: (data['qrToken'] ?? '').toString(),
      history: history,
    );
  }

  static ProductRecord productFromMap(String id, Map<String, Object?> data) {
    return ProductRecord(
      productId: id,
      manufacturerId: (data['manufacturerId'] ?? '').toString(),
      brand: (data['brand'] ?? '').toString(),
      model: (data['model'] ?? '').toString(),
      category: (data['category'] ?? 'other').toString(),
      defaultWarrantyMonths:
          (data['defaultWarrantyMonths'] as num?)?.toInt() ?? 12,
      serialFormat: (data['serialFormat'] ?? '').toString(),
      serialHint: (data['serialHint'] ?? '').toString(),
      policyId: (data['policyId'] ?? '').toString(),
    );
  }

  static AuthorisationRecord authorisationFromMap(
    String id,
    Map<String, Object?> data,
  ) {
    final cats = (data['categories'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    return AuthorisationRecord(
      id: id,
      manufacturerId: (data['manufacturerId'] ?? '').toString(),
      manufacturerName: (data['manufacturerName'] ?? '').toString(),
      retailerId: (data['retailerId'] ?? '').toString(),
      retailerName: (data['retailerName'] ?? '').toString(),
      categories: cats,
      status: parseAuthorisationStatus(data['status']),
      decidedOn: (data['decidedOn'] ?? '').toString(),
    );
  }

  static BusinessAccount businessFromMap(
    String id,
    String kind,
    Map<String, Object?> data,
  ) {
    return BusinessAccount(
      id: id,
      kind: kind,
      name: (data['brandName'] ?? data['shopName'] ?? data['name'] ?? '')
          .toString(),
      city: (data['city'] ?? '').toString(),
      contact: (data['contact'] ?? '').toString(),
      status: parseBusinessStatus(data['status']),
    );
  }

  static AuditLogEntry auditLogFromMap(String id, Map<String, Object?> data) {
    return AuditLogEntry(
      id: id,
      actorRole: (data['actorRole'] ?? '').toString(),
      action: (data['action'] ?? '').toString(),
      subjectId: (data['subjectId'] ?? '').toString(),
      at: parseDateTime(data['at']),
    );
  }

  static FlagRecord flagFromMap(String id, Map<String, Object?> data) {
    return FlagRecord(
      id: id,
      kind: (data['kind'] ?? 'flag').toString(),
      retailerName: (data['retailerName'] ?? data['retailerId'] ?? '').toString(),
      detail: (data['detail'] ?? '').toString(),
      at: parseDateTime(data['createdAt'] ?? data['at']),
    );
  }

  static NotificationItem notificationFromMap(
    String id,
    Map<String, Object?> data,
  ) {
    return NotificationItem(
      id: id,
      title: (data['title'] ?? '').toString(),
      body: (data['body'] ?? '').toString(),
      at: parseDateTime(data['createdAt'] ?? data['at']),
      isRead: data['readAt'] != null,
    );
  }

  static ClaimRecord claimFromMap(String id, Map<String, Object?> data) {
    final explanationMap =
        (data['explanation'] as Map?)?.cast<String, Object?>() ?? const {};
    final rawClauses = (explanationMap['clausesUsed'] as List?) ?? const [];
    final clauses = rawClauses.whereType<Map>().map((c) {
      final cm = c.cast<String, Object?>();
      return PolicyClause(
        id: (cm['clauseId'] ?? cm['id'] ?? '').toString(),
        heading: (cm['heading'] ?? 'Policy Clause').toString(),
        text: (cm['text'] ?? '').toString(),
      );
    }).toList();

    return ClaimRecord(
      id: id,
      warrantyId: (data['warrantyId'] ?? '').toString(),
      productLabel: (data['productLabel'] ?? data['warrantyId'] ?? '').toString(),
      brand: (data['brand'] ?? data['manufacturerId'] ?? '').toString(),
      description: (data['description'] ?? '').toString(),
      status: parseClaimStatus(data['status']),
      suggestedCategory: parseClaimCategory(data['aiCategory'] ?? data['suggestedCategory']),
      needsHumanReview: data['needsHumanReview'] == true,
      createdAt: parseDateTime(data['createdAt'] ?? data['at']),
      explanation: ExplanationRecord(
        id: (data['explanationId'] ?? id).toString(),
        factsUsed: [
          ExplanationFact(
            key: 'status',
            value: (data['status'] ?? 'submitted').toString(),
          ),
          ExplanationFact(
            key: 'advisory_category',
            value: (data['aiCategory'] ?? 'out_of_scope').toString(),
          ),
        ],
        clausesUsed: clauses,
        reasoningSteps: const [
          'Advisory classification generated server-side; manufacturer decides final outcome.',
        ],
        advisory: true,
        promptVersion: 'claim-draft.v1',
      ),
    );
  }

  static WorkflowRun workflowRunFromMap(String id, Map<String, Object?> data) {
    final rawSteps = (data['steps'] as List?) ?? const [];
    final steps = rawSteps.whereType<Map>().map((entry) {
      final m = entry.cast<String, Object?>();
      final statusRaw = m['status']?.toString();
      final status = statusRaw == 'failed'
          ? WorkflowStepStatus.failed
          : statusRaw == 'skipped'
              ? WorkflowStepStatus.skipped
              : WorkflowStepStatus.ok;
      return WorkflowStep(
        name: (m['name'] ?? '').toString(),
        status: status,
        detail: (m['detail'] ?? '').toString(),
        at: parseDateTime(m['at']),
      );
    }).toList();

    return WorkflowRun(
      id: id,
      type: (data['type'] ?? 'issue_warranty').toString(),
      subjectLabel: (data['subjectLabel'] ?? data['subjectId'] ?? '').toString(),
      outcome: (data['outcome'] ?? '').toString(),
      startedAt: parseDateTime(data['startedAt']),
      steps: steps,
    );
  }
}

/// Live Firestore read repository scoped strictly to the signed-in role's rules.
class LiveFirestoreRepository {
  LiveFirestoreRepository(this._db);

  final FirebaseFirestore _db;

  Future<List<WarrantyRecord>> fetchCustomerWarranties(String uid) async {
    final snap = await _db
        .collection('warranties')
        .where('customerUid', isEqualTo: uid)
        .orderBy('expiresOn')
        .limit(50)
        .get();
    return snap.docs
        .map((d) => FirestoreMappers.warrantyFromMap(d.id, d.data()))
        .toList();
  }

  Future<List<WarrantyRecord>> fetchRetailerWarranties(String retailerId) async {
    final snap = await _db
        .collection('warranties')
        .where('retailerId', isEqualTo: retailerId)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .get();
    return snap.docs
        .map((d) => FirestoreMappers.warrantyFromMap(d.id, d.data()))
        .toList();
  }

  Future<List<WarrantyRecord>> fetchManufacturerWarranties(
    String manufacturerId,
  ) async {
    final snap = await _db
        .collection('warranties')
        .where('manufacturerId', isEqualTo: manufacturerId)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .get();
    return snap.docs
        .map((d) => FirestoreMappers.warrantyFromMap(d.id, d.data()))
        .toList();
  }

  Future<List<ProductRecord>> fetchManufacturerProducts(
    String manufacturerId,
  ) async {
    final snap = await _db
        .collection('products')
        .where('manufacturerId', isEqualTo: manufacturerId)
        .limit(50)
        .get();
    return snap.docs
        .map((d) => FirestoreMappers.productFromMap(d.id, d.data()))
        .toList();
  }

  Future<List<BusinessAccount>> fetchAllBusinessesForAdmin() async {
    final results = await Future.wait([
      _db.collection('manufacturers').limit(50).get(),
      _db.collection('retailers').limit(50).get(),
    ]);
    return [
      ...results[0].docs.map(
            (d) => FirestoreMappers.businessFromMap(d.id, 'manufacturer', d.data()),
          ),
      ...results[1].docs.map(
            (d) => FirestoreMappers.businessFromMap(d.id, 'retailer', d.data()),
          ),
    ];
  }

  Future<List<AuditLogEntry>> fetchAuditLogs({int limit = 50}) async {
    final snap = await _db
        .collection('auditLogs')
        .orderBy('at', descending: true)
        .limit(limit)
        .get();
    return snap.docs
        .map((d) => FirestoreMappers.auditLogFromMap(d.id, d.data()))
        .toList();
  }

  Future<List<FlagRecord>> fetchFlags({int limit = 50}) async {
    final snap = await _db.collection('flags').limit(limit).get();
    return snap.docs
        .map((d) => FirestoreMappers.flagFromMap(d.id, d.data()))
        .toList();
  }

  Future<List<NotificationItem>> fetchNotifications(String uid) async {
    final snap = await _db
        .collection('notifications')
        .where('toUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .get();
    return snap.docs
        .map((d) => FirestoreMappers.notificationFromMap(d.id, d.data()))
        .toList();
  }

  Future<void> markNotificationRead(String notificationId) async {
    await _db
        .collection('notifications')
        .doc(notificationId)
        .update({'readAt': FieldValue.serverTimestamp()});
  }

  Future<List<ClaimRecord>> fetchCustomerClaims(String uid) async {
    final snap = await _db
        .collection('claims')
        .where('customerUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .get();
    return snap.docs
        .map((d) => FirestoreMappers.claimFromMap(d.id, d.data()))
        .toList();
  }

  Future<List<ClaimRecord>> fetchManufacturerClaims(String manufacturerId) async {
    final snap = await _db
        .collection('claims')
        .where('manufacturerId', isEqualTo: manufacturerId)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .get();
    return snap.docs
        .map((d) => FirestoreMappers.claimFromMap(d.id, d.data()))
        .toList();
  }

  Future<List<AuthorisationRecord>> fetchManufacturerAuthorisations(
    String manufacturerId,
  ) async {
    final snap = await _db
        .collection('authorisations')
        .where('manufacturerId', isEqualTo: manufacturerId)
        .limit(50)
        .get();
    return snap.docs
        .map((d) => FirestoreMappers.authorisationFromMap(d.id, d.data()))
        .toList();
  }

  Future<List<AuthorisationRecord>> fetchRetailerAuthorisations(
    String retailerId,
  ) async {
    final snap = await _db
        .collection('authorisations')
        .where('retailerId', isEqualTo: retailerId)
        .limit(50)
        .get();
    return snap.docs
        .map((d) => FirestoreMappers.authorisationFromMap(d.id, d.data()))
        .toList();
  }

  Future<List<WorkflowRun>> fetchWorkflowRuns({String? actorUid}) async {
    final base = _db.collection('workflowRuns');
    final query = actorUid != null
        ? base
            .where('actorUid', isEqualTo: actorUid)
            .orderBy('startedAt', descending: true)
            .limit(30)
        : base.orderBy('startedAt', descending: true).limit(30);
    final snap = await query.get();
    return snap.docs
        .map((d) => FirestoreMappers.workflowRunFromMap(d.id, d.data()))
        .toList();
  }
}

/// Provides `LiveFirestoreRepository` when Firebase is initialized, otherwise `null`.
final liveFirestoreRepositoryProvider = Provider<LiveFirestoreRepository?>((ref) {
  if (Firebase.apps.isEmpty) return null;
  return LiveFirestoreRepository(FirebaseFirestore.instance);
});
