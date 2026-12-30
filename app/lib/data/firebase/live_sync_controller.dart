import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/app_router.dart';
import '../models/trusttag_models.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'live_repository.dart';

/// Role-scoped live snapshot returned by Firestore after authentication.
class LiveSyncSnapshot {
  const LiveSyncSnapshot({
    this.warranties,
    this.products,
    this.authorisations,
    this.claims,
    this.workflowRuns,
    this.businesses,
    this.flags,
    this.auditLogs,
    this.notifications,
  });

  final List<WarrantyRecord>? warranties;
  final List<ProductRecord>? products;
  final List<AuthorisationRecord>? authorisations;
  final List<ClaimRecord>? claims;
  final List<WorkflowRun>? workflowRuns;
  final List<BusinessAccount>? businesses;
  final List<FlagRecord>? flags;
  final List<AuditLogEntry>? auditLogs;
  final List<NotificationItem>? notifications;
}

/// Coordinates role-scoped Firestore reads and server-side HTTP API mutations
/// while strictly honouring `firestore.rules` and server-decides architecture.
class LiveSyncController {
  LiveSyncController({
    required this.apiClient,
    required this.repository,
  });

  final TrustTagApiClient apiClient;
  final LiveFirestoreRepository? repository;

  Future<T?> _safe<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on Object {
      return null;
    }
  }

  /// Fetches ONLY the collections permitted for [session.role].
  Future<LiveSyncSnapshot> fetchSnapshotForSession(AuthSession session) async {
    final repo = repository;
    if (repo == null) return const LiveSyncSnapshot();

    switch (session.role) {
      case UserRole.admin:
        final businesses = await _safe(repo.fetchAllBusinessesForAdmin);
        final flags = await _safe(repo.fetchFlags);
        final auditLogs = await _safe(repo.fetchAuditLogs);
        final workflowRuns = await _safe(() => repo.fetchWorkflowRuns());
        return LiveSyncSnapshot(
          businesses: businesses,
          flags: flags,
          auditLogs: auditLogs,
          workflowRuns: workflowRuns,
        );

      case UserRole.manufacturer:
        final bizId = session.businessId;
        if (bizId == null || bizId.isEmpty) {
          return const LiveSyncSnapshot();
        }
        final warranties = await _safe(() => repo.fetchManufacturerWarranties(bizId));
        final products = await _safe(() => repo.fetchManufacturerProducts(bizId));
        final auths = await _safe(() => repo.fetchManufacturerAuthorisations(bizId));
        final claims = await _safe(() => repo.fetchManufacturerClaims(bizId));
        final runs = await _safe(() => repo.fetchWorkflowRuns(actorUid: session.uid));
        return LiveSyncSnapshot(
          warranties: warranties,
          products: products,
          authorisations: auths,
          claims: claims,
          workflowRuns: runs,
        );

      case UserRole.retailer:
        final bizId = session.businessId;
        if (bizId == null || bizId.isEmpty) {
          return const LiveSyncSnapshot();
        }
        final warranties = await _safe(() => repo.fetchRetailerWarranties(bizId));
        final auths = await _safe(() => repo.fetchRetailerAuthorisations(bizId));
        final runs = await _safe(() => repo.fetchWorkflowRuns(actorUid: session.uid));
        return LiveSyncSnapshot(
          warranties: warranties,
          authorisations: auths,
          workflowRuns: runs,
        );

      case UserRole.customer:
        final warranties = await _safe(() => repo.fetchCustomerWarranties(session.uid));
        final claims = await _safe(() => repo.fetchCustomerClaims(session.uid));
        final notifications = await _safe(() => repo.fetchNotifications(session.uid));
        final runs = await _safe(() => repo.fetchWorkflowRuns(actorUid: session.uid));
        return LiveSyncSnapshot(
          warranties: warranties,
          claims: claims,
          notifications: notifications,
          workflowRuns: runs,
        );

      case UserRole.signedOut:
        return const LiveSyncSnapshot();
    }
  }

  /// Sends a business verification decision through `/api/adminDecideBusiness`.
  Future<void> decideBusiness({
    required BusinessAccount business,
    required BusinessStatus status,
  }) async {
    final decision = switch (status) {
      BusinessStatus.verified => 'verified',
      BusinessStatus.rejected => 'rejected',
      BusinessStatus.suspended => 'suspended',
      BusinessStatus.pending => 'rejected',
    };
    await apiClient.adminDecideBusiness(
      businessId: business.id,
      kind: business.kind,
      decision: decision,
    );
  }

  /// Sends an authorisation decision through `/api/decideAuthorisation`.
  Future<void> decideAuthorisation({
    required String authId,
    required AuthorisationStatus status,
  }) async {
    final decision = switch (status) {
      AuthorisationStatus.approved => 'approved',
      AuthorisationStatus.revoked => 'revoked',
      _ => 'rejected',
    };
    await apiClient.decideAuthorisation(authId: authId, decision: decision);
  }

  /// Sends a claim status transition through `/api/updateClaimStatus`.
  Future<void> updateClaimStatus({
    required String claimId,
    required ClaimStatus status,
  }) async {
    final wire = switch (status) {
      ClaimStatus.inReview => 'in_review',
      ClaimStatus.moreInfoNeeded => 'more_info_needed',
      ClaimStatus.approvedByManufacturer => 'approved_by_manufacturer',
      ClaimStatus.declinedByManufacturer => 'declined_by_manufacturer',
      ClaimStatus.closed => 'closed',
      ClaimStatus.submitted => 'in_review',
    };
    await apiClient.updateClaimStatus(claimId: claimId, status: wire);
  }

  /// Marks a notification read directly in Firestore (allowed by `firestore.rules`).
  Future<void> markNotificationRead(String notificationId) async {
    final repo = repository;
    if (repo == null) return;
    await repo.markNotificationRead(notificationId);
  }

  /// Calls the live Gemini-backed `/api/askAssistant` endpoint and parses the response.
  Future<AssistantMessage> askAssistant({
    required WarrantyRecord warranty,
    required String question,
    required String replyId,
  }) async {
    final res = await apiClient.askAssistant(
      warrantyId: warranty.id,
      question: question,
    );
    final answer = (res['answer'] ?? '').toString();
    final refused = res['refused'] == true;
    final clauseIds = ((res['clauseIds'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();
    final explanationId = (res['explanationId'] ?? replyId).toString();

    return AssistantMessage(
      id: replyId,
      isUser: false,
      text: answer,
      refused: refused,
      clauseIds: clauseIds,
      explanation: ExplanationRecord(
        id: explanationId,
        factsUsed: [
          ExplanationFact(key: 'warranty_id', value: warranty.id),
          ExplanationFact(key: 'refused', value: refused.toString()),
        ],
        clausesUsed: [
          for (final id in clauseIds)
            PolicyClause(id: id, heading: 'Clause $id', text: 'Cited policy clause'),
        ],
        reasoningSteps: const [
          'Generated live by server-side Gemini assistant using retrieved policy clauses.',
          'Explanation stored in Firestore explanations collection.',
        ],
        advisory: true,
        promptVersion: 'policy-answer.v1',
      ),
    );
  }

  /// Persists a customer-uploaded warranty via `/api/addCustomerWarranty`.
  Future<Map<String, dynamic>> addCustomerWarranty({
    required String brand,
    required String model,
    required String serialNumber,
    required String purchaseOn,
    required int warrantyMonths,
  }) {
    return apiClient.addCustomerWarranty(
      brand: brand,
      model: model,
      serialNumber: serialNumber,
      purchaseOn: purchaseOn,
      warrantyMonths: warrantyMonths,
    );
  }

  /// Issues a live warranty via the 9-step server workflow `/api/issueWarranty`.
  Future<Map<String, dynamic>> issueWarranty({
    required String customerPhone,
    required String productId,
    required String serialNumber,
    required String purchaseOn,
    String? idempotencyKey,
  }) {
    return apiClient.issueWarranty(
      customerPhone: customerPhone,
      productId: productId,
      serialNumber: serialNumber,
      purchaseOn: purchaseOn,
      idempotencyKey: idempotencyKey,
    );
  }

  /// Purchases an idempotent test-mode renewal via `/api/purchaseRenewal`.
  Future<Map<String, dynamic>> purchaseRenewal({
    required String requestId,
    required String warrantyId,
    required String planId,
    required String testPaymentToken,
  }) {
    return apiClient.purchaseRenewal(
      requestId: requestId,
      warrantyId: warrantyId,
      planId: planId,
      testPaymentToken: testPaymentToken,
    );
  }

  Future<Map<String, dynamic>> startClaimDraft({
    required String warrantyId,
    required String description,
  }) {
    return apiClient.startClaimDraft(
      warrantyId: warrantyId,
      description: description,
    );
  }

  Future<Map<String, dynamic>> submitClaim({
    required String draftId,
    required String confirmationToken,
  }) {
    return apiClient.submitClaim(
      draftId: draftId,
      confirmationToken: confirmationToken,
    );
  }

  Future<Map<String, dynamic>> exportMyData() => apiClient.exportMyData();
  Future<Map<String, dynamic>> deleteMyData() => apiClient.deleteMyData();
}

final liveSyncControllerProvider = Provider<LiveSyncController>((ref) {
  return LiveSyncController(
    apiClient: ref.watch(trustTagApiClientProvider),
    repository: ref.watch(liveFirestoreRepositoryProvider),
  );
});
