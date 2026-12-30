import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:trusttag_app/core/router/app_router.dart';
import 'package:trusttag_app/data/firebase/api_client.dart';
import 'package:trusttag_app/data/firebase/auth_service.dart';
import 'package:trusttag_app/data/firebase/live_repository.dart';
import 'package:trusttag_app/data/firebase/live_sync_controller.dart';
import 'package:trusttag_app/data/models/trusttag_models.dart';

class _FakeLiveRepo implements LiveFirestoreRepository {
  final List<String> calls = [];

  @override
  Future<List<BusinessAccount>> fetchAllBusinessesForAdmin() async {
    calls.add('admin.businesses');
    return const [
      BusinessAccount(
        id: 'ret-1',
        kind: 'retailer',
        name: 'Metro Electronics',
        city: 'Mumbai',
        contact: 'desk@metro.in',
        status: BusinessStatus.pending,
      ),
    ];
  }

  @override
  Future<List<FlagRecord>> fetchFlags({int limit = 50}) async {
    calls.add('admin.flags');
    return const [];
  }

  @override
  Future<List<AuditLogEntry>> fetchAuditLogs({int limit = 50}) async {
    calls.add('admin.auditLogs');
    return const [];
  }

  @override
  Future<List<WorkflowRun>> fetchWorkflowRuns({String? actorUid}) async {
    calls.add('workflowRuns:${actorUid ?? "all"}');
    return const [];
  }

  @override
  Future<List<WarrantyRecord>> fetchCustomerWarranties(String uid) async {
    calls.add('customer.warranties:$uid');
    return const [];
  }

  @override
  Future<List<ClaimRecord>> fetchCustomerClaims(String uid) async {
    calls.add('customer.claims:$uid');
    return const [];
  }

  @override
  Future<List<NotificationItem>> fetchNotifications(String uid) async {
    calls.add('customer.notifications:$uid');
    return const [];
  }

  @override
  Future<List<WarrantyRecord>> fetchManufacturerWarranties(String id) async {
    calls.add('manufacturer.warranties:$id');
    return const [];
  }

  @override
  Future<List<ProductRecord>> fetchManufacturerProducts(String id) async {
    calls.add('manufacturer.products:$id');
    return const [];
  }

  @override
  Future<List<AuthorisationRecord>> fetchManufacturerAuthorisations(
    String id,
  ) async {
    calls.add('manufacturer.authorisations:$id');
    return const [];
  }

  @override
  Future<List<ClaimRecord>> fetchManufacturerClaims(String id) async {
    calls.add('manufacturer.claims:$id');
    return const [];
  }

  @override
  Future<List<WarrantyRecord>> fetchRetailerWarranties(String id) async {
    calls.add('retailer.warranties:$id');
    return const [];
  }

  @override
  Future<List<AuthorisationRecord>> fetchRetailerAuthorisations(String id) async {
    calls.add('retailer.authorisations:$id');
    return const [];
  }

  @override
  Future<void> markNotificationRead(String notificationId) async {
    calls.add('notification.read:$notificationId');
  }
}

void main() {
  TrustTagApiClient buildClient(List<http.Request> seen) {
    final mockHttp = MockClient((req) async {
      seen.add(req);
      if (req.url.path == '/api/askAssistant') {
        return http.Response(
          jsonEncode({
            'result': {
              'answer': 'Water damage is excluded under clause 2.1.',
              'clauseIds': ['2.1'],
              'explanationId': 'exp-live-1',
              'refused': false,
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response(
        jsonEncode({'result': {'ok': true}}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    return TrustTagApiClient(
      baseUrl: 'http://127.0.0.1:8080',
      httpClient: mockHttp,
      getIdToken: () async => 'fake-id-token',
    );
  }

  test('syncs only role-scoped collections for admin, manufacturer, retailer, and customer', () async {
    final repo = _FakeLiveRepo();
    final controller = LiveSyncController(
      apiClient: buildClient([]),
      repository: repo,
    );

    await controller.fetchSnapshotForSession(
      const AuthSession(uid: 'adm-1', role: UserRole.admin, idToken: 't'),
    );
    expect(
      repo.calls,
      ['admin.businesses', 'admin.flags', 'admin.auditLogs', 'workflowRuns:all'],
    );

    repo.calls.clear();
    await controller.fetchSnapshotForSession(
      const AuthSession(
        uid: 'mfr-u1',
        role: UserRole.manufacturer,
        idToken: 't',
        businessId: 'mfg-1',
      ),
    );
    expect(repo.calls, [
      'manufacturer.warranties:mfg-1',
      'manufacturer.products:mfg-1',
      'manufacturer.authorisations:mfg-1',
      'manufacturer.claims:mfg-1',
      'workflowRuns:mfr-u1',
    ]);

    repo.calls.clear();
    await controller.fetchSnapshotForSession(
      const AuthSession(
        uid: 'ret-u1',
        role: UserRole.retailer,
        idToken: 't',
        businessId: 'ret-1',
      ),
    );
    expect(repo.calls, [
      'retailer.warranties:ret-1',
      'retailer.authorisations:ret-1',
      'workflowRuns:ret-u1',
    ]);

    repo.calls.clear();
    await controller.fetchSnapshotForSession(
      const AuthSession(uid: 'cust-1', role: UserRole.customer, idToken: 't'),
    );
    expect(repo.calls, [
      'customer.warranties:cust-1',
      'customer.claims:cust-1',
      'customer.notifications:cust-1',
      'workflowRuns:cust-1',
    ]);
  });

  test('delegates live business, auth, claim, and Gemini assistant actions to HTTP API', () async {
    final seen = <http.Request>[];
    final repo = _FakeLiveRepo();
    final controller = LiveSyncController(
      apiClient: buildClient(seen),
      repository: repo,
    );

    await controller.decideBusiness(
      business: const BusinessAccount(
        id: 'ret-1',
        kind: 'retailer',
        name: 'Metro',
        city: 'Mumbai',
        contact: 'desk@metro.in',
        status: BusinessStatus.pending,
      ),
      status: BusinessStatus.verified,
    );
    await controller.decideAuthorisation(
      authId: 'auth-1',
      status: AuthorisationStatus.approved,
    );
    await controller.updateClaimStatus(
      claimId: 'clm-1',
      status: ClaimStatus.approvedByManufacturer,
    );
    await controller.markNotificationRead('not-1');

    final reply = await controller.askAssistant(
      warranty: const WarrantyRecord(
        id: 'wt-1',
        manufacturerId: 'mfg-1',
        retailerId: 'ret-1',
        retailerName: 'Metro',
        brand: 'Aster',
        model: 'AW-7',
        category: 'washing_machine',
        serialDisplay: 'AST-1',
        customerPhoneMasked: '+91 ******0001',
        purchaseOn: '2026-12-01',
        warrantyMonths: 24,
        expiresOn: '2028-12-01',
        status: StoredWarrantyStatus.active,
        verificationLevel: VerificationLevel.brandVerified,
        policyId: 'pol-1',
        qrToken: 'tok',
        history: [],
      ),
      question: 'Is water damage covered?',
      replyId: 'm-2',
    );

    expect(seen.map((r) => r.url.path), [
      '/api/adminDecideBusiness',
      '/api/decideAuthorisation',
      '/api/updateClaimStatus',
      '/api/askAssistant',
    ]);
    expect(seen.every((r) => r.headers['authorization'] == 'Bearer fake-id-token'), isTrue);
    expect(repo.calls, ['notification.read:not-1']);
    expect(reply.clauseIds, ['2.1']);
    expect(reply.explanation?.id, 'exp-live-1');
    expect(reply.refused, isFalse);
  });

  test('delegates warranty, renewal, claim draft/submit, and DPDP privacy calls to HTTP API', () async {
    final seen = <http.Request>[];
    final controller = LiveSyncController(
      apiClient: buildClient(seen),
      repository: _FakeLiveRepo(),
    );

    await controller.addCustomerWarranty(
      brand: 'Aster',
      model: 'AirCool 1.5T',
      serialNumber: 'AC-901244',
      purchaseOn: '2026-12-01',
      warrantyMonths: 12,
    );
    await controller.issueWarranty(
      customerPhone: '+919000000002',
      productId: 'prod-1',
      serialNumber: 'AS-654321',
      purchaseOn: '2026-12-20',
      idempotencyKey: 'iss-1',
    );
    await controller.purchaseRenewal(
      requestId: 'ren-1',
      warrantyId: 'wt-1',
      planId: 'plan-1',
      testPaymentToken: 'test-token-ok',
    );
    await controller.startClaimDraft(
      warrantyId: 'wt-1',
      description: 'Motor stopped working during wash cycle.',
    );
    await controller.submitClaim(
      draftId: 'draft-1',
      confirmationToken: 'tok-confirm-123456',
    );
    await controller.exportMyData();
    await controller.deleteMyData();

    expect(seen.map((r) => r.url.path), [
      '/api/addCustomerWarranty',
      '/api/issueWarranty',
      '/api/purchaseRenewal',
      '/api/startClaimDraft',
      '/api/submitClaim',
      '/api/exportMyData',
      '/api/deleteMyData',
    ]);
    expect(seen[1].headers['idempotency-key'], 'iss-1');
    expect(seen[2].headers['idempotency-key'], 'ren-1');
    expect(jsonDecode(seen[6].body), {'confirm': true});
  });
}
