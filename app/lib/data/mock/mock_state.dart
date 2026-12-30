import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cache/ttl_memory_cache.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/optimistic_action.dart';
import '../firebase/auth_service.dart';
import '../firebase/live_sync_controller.dart';
import '../models/trusttag_models.dart';
import 'mock_dataset.dart';

/// Local interactive state for the frontend-first clickable prototype.
/// No writes go to Firebase until backend phases are wired in.
class MockAppState {
  MockAppState({
    required this.warranties,
    required this.products,
    required this.plans,
    required this.authorisations,
    required this.claims,
    required this.workflowRuns,
    required this.businesses,
    required this.flags,
    required this.auditLogs,
    required this.notifications,
    required this.messagesByWarranty,
    this.isLiveMode = false,
  });

  final bool isLiveMode;

  final List<WarrantyRecord> warranties;
  final List<ProductRecord> products;
  final List<RenewalPlan> plans;
  final List<AuthorisationRecord> authorisations;
  final List<ClaimRecord> claims;
  final List<WorkflowRun> workflowRuns;
  final List<BusinessAccount> businesses;
  final List<FlagRecord> flags;
  final List<AuditLogEntry> auditLogs;
  final List<NotificationItem> notifications;
  final Map<String, List<AssistantMessage>> messagesByWarranty;

  /// Pre-indexed O(1) lookup maps to prevent repeated linear scans (N+1) in UI.
  late final Map<String, WarrantyRecord> warrantiesById = {
    for (final w in warranties) w.id: w,
  };

  late final Map<String, ProductRecord> productsById = {
    for (final p in products) p.productId: p,
  };

  late final Map<String, List<RenewalPlan>> plansByCategory = () {
    final map = <String, List<RenewalPlan>>{};
    for (final plan in plans) {
      map.putIfAbsent(plan.category, () => <RenewalPlan>[]).add(plan);
    }
    return map;
  }();

  late final Set<String> registeredSerialKeys = {
    for (final w in warranties)
      '${w.manufacturerId}:${Formatters.normaliseSerial(w.serialDisplay)}',
  };

  late final bool hasUnreadNotifications =
      notifications.any((n) => !n.isRead);

  MockAppState copyWith({
    List<WarrantyRecord>? warranties,
    List<ProductRecord>? products,
    List<RenewalPlan>? plans,
    List<AuthorisationRecord>? authorisations,
    List<ClaimRecord>? claims,
    List<WorkflowRun>? workflowRuns,
    List<BusinessAccount>? businesses,
    List<FlagRecord>? flags,
    List<AuditLogEntry>? auditLogs,
    List<NotificationItem>? notifications,
    Map<String, List<AssistantMessage>>? messagesByWarranty,
    bool? isLiveMode,
  }) {
    return MockAppState(
      warranties: warranties ?? this.warranties,
      products: products ?? this.products,
      plans: plans ?? this.plans,
      authorisations: authorisations ?? this.authorisations,
      claims: claims ?? this.claims,
      workflowRuns: workflowRuns ?? this.workflowRuns,
      businesses: businesses ?? this.businesses,
      flags: flags ?? this.flags,
      auditLogs: auditLogs ?? this.auditLogs,
      notifications: notifications ?? this.notifications,
      messagesByWarranty: messagesByWarranty ?? this.messagesByWarranty,
      isLiveMode: isLiveMode ?? this.isLiveMode,
    );
  }
}

class MockAppNotifier extends Notifier<MockAppState> {
  @override
  MockAppState build() {
    return MockAppState(
      warranties: MockDataset.warranties,
      products: MockDataset.products,
      plans: MockDataset.plans,
      authorisations: MockDataset.authorisations,
      claims: MockDataset.claims,
      workflowRuns: MockDataset.workflowRuns,
      businesses: MockDataset.businesses,
      flags: MockDataset.flags,
      auditLogs: MockDataset.auditLogs,
      notifications: MockDataset.notifications,
      messagesByWarranty: const {},
    );
  }

  /// Adds a customer-uploaded document warranty (`customer_uploaded` level).
  void addCustomerWarranty({
    required String brand,
    required String model,
    required String category,
    required String serialNumber,
    required String purchaseOn,
    required int warrantyMonths,
  }) {
    final cleanSerial = Formatters.normaliseSerial(serialNumber);
    final expiresOn = Formatters.addMonthsClamped(purchaseOn, warrantyMonths);
    final id = 'wt-self-${state.warranties.length + 1}';
    final record = WarrantyRecord(
      id: id,
      manufacturerId: 'self',
      retailerId: 'self',
      retailerName: 'Uploaded by you',
      brand: brand.trim(),
      model: model.trim(),
      category: category,
      serialDisplay: cleanSerial,
      customerPhoneMasked: '+91 ******0001',
      purchaseOn: purchaseOn,
      warrantyMonths: warrantyMonths,
      expiresOn: expiresOn,
      status: Formatters.daysUntil(expiresOn, mockNowUtc) < 0
          ? StoredWarrantyStatus.expired
          : StoredWarrantyStatus.active,
      verificationLevel: VerificationLevel.customerUploaded,
      policyId: 'polWM',
      qrToken: 'TT-QR-SELF-${state.warranties.length + 1}',
      history: [
        WarrantyHistoryEvent(
          type: 'Uploaded',
          at: mockNowUtc,
          detail: 'Added by customer from bill or document.',
        ),
      ],
    );
    state = state.copyWith(warranties: [record, ...state.warranties]);
  }

  /// Simulates test-mode renewal and records history + audit + notification.
  void renewWarranty({
    required String warrantyId,
    required RenewalPlan plan,
  }) {
    final now = mockNowUtc;
    final updated = [
      for (final w in state.warranties)
        if (w.id == warrantyId)
          () {
            final daysLeft = Formatters.daysUntil(w.expiresOn, now);
            final base = daysLeft >= 0 ? w.expiresOn : Formatters.toIndiaDate(now);
            final nextExpiry = Formatters.addMonthsClamped(base, plan.addMonths);
            return w.copyWith(
              expiresOn: nextExpiry,
              status: StoredWarrantyStatus.active,
              warrantyMonths: w.warrantyMonths + plan.addMonths,
              history: [
                ...w.history,
                WarrantyHistoryEvent(
                  type: 'Renewed',
                  at: now,
                  detail:
                      '${plan.name} (test mode) • extended to ${Formatters.formatIndiaDate(nextExpiry)}.',
                ),
              ],
            );
          }()
        else
          w,
    ];
    state = state.copyWith(
      warranties: updated,
      notifications: [
        NotificationItem(
          id: 'not-${state.notifications.length + 1}',
          title: 'Warranty renewed',
          body: '${plan.name} applied (test mode). Receipt generated.',
          at: now,
        ),
        ...state.notifications,
      ],
      auditLogs: [
        AuditLogEntry(
          id: 'aud-${900 + state.auditLogs.length + 1}',
          actorRole: 'customer',
          action: 'renewal.completed_test',
          subjectId: warrantyId,
          at: now,
        ),
        ...state.auditLogs,
      ],
    );
  }

  /// Runs the explainable warranty issuance workflow for a retailer.
  WorkflowRun issueWarranty({
    required String customerPhone,
    required ProductRecord product,
    required String rawSerial,
    required String purchaseOn,
  }) {
    final now = mockNowUtc;
    final cleanSerial = Formatters.normaliseSerial(rawSerial);
    final steps = <WorkflowStep>[];

    final authorised = state.authorisations.any(
      (a) =>
          a.manufacturerId == product.manufacturerId &&
          a.retailerId == 'retV' &&
          a.status == AuthorisationStatus.approved &&
          (a.categories.isEmpty || a.categories.contains(product.category)),
    );
    steps.add(
      WorkflowStep(
        name: 'Retailer verified',
        status: WorkflowStepStatus.ok,
        detail: 'Metro Electronics is verified',
        at: now,
      ),
    );
    steps.add(
      WorkflowStep(
        name: 'Authorisation check',
        status: authorised ? WorkflowStepStatus.ok : WorkflowStepStatus.failed,
        detail: authorised
            ? 'Approved for ${product.category}'
            : 'RETAILER_NOT_AUTHORISED for ${product.brand} (${product.category})',
        at: now,
      ),
    );

    if (!authorised) {
      return _recordFailedRun(
        product: product,
        serial: cleanSerial,
        steps: steps,
        now: now,
      );
    }

    final formatOk = RegExp(product.serialFormat).hasMatch(cleanSerial);
    steps.add(
      WorkflowStep(
        name: 'Serial format',
        status: formatOk ? WorkflowStepStatus.ok : WorkflowStepStatus.failed,
        detail: formatOk
            ? '$cleanSerial matches ${product.serialFormat}'
            : 'SERIAL_FORMAT_INVALID (expected e.g. ${product.serialHint})',
        at: now,
      ),
    );
    if (!formatOk) {
      return _recordFailedRun(
        product: product,
        serial: cleanSerial,
        steps: steps,
        now: now,
      );
    }

    final duplicate = state.registeredSerialKeys
        .contains('${product.manufacturerId}:$cleanSerial');
    steps.add(
      WorkflowStep(
        name: 'Serial uniqueness',
        status: duplicate ? WorkflowStepStatus.failed : WorkflowStepStatus.ok,
        detail: duplicate
            ? 'SERIAL_ALREADY_REGISTERED for ${product.brand}'
            : '$cleanSerial reserved',
        at: now,
      ),
    );
    if (duplicate) {
      state = state.copyWith(
        flags: [
          FlagRecord(
            id: 'flg-${state.flags.length + 1}',
            kind: 'duplicate_serial_attempt',
            retailerName: 'Metro Electronics',
            detail: 'Serial $cleanSerial submitted again for ${product.brand}.',
            at: now,
          ),
          ...state.flags,
        ],
      );
      return _recordFailedRun(
        product: product,
        serial: cleanSerial,
        steps: steps,
        now: now,
      );
    }

    final expiresOn =
        Formatters.addMonthsClamped(purchaseOn, product.defaultWarrantyMonths);
    final warrantyId = 'wt-2026-00${state.warranties.length + 41}';
    steps.add(
      WorkflowStep(
        name: 'Expiry computed',
        status: WorkflowStepStatus.ok,
        detail:
            '${product.defaultWarrantyMonths} months from ${Formatters.formatIndiaDate(purchaseOn)} is ${Formatters.formatIndiaDate(expiresOn)}',
        at: now,
      ),
    );
    steps.add(
      WorkflowStep(
        name: 'Issued & notified',
        status: WorkflowStepStatus.ok,
        detail: 'brand_verified • linked to ${Formatters.maskPhone(customerPhone)}',
        at: now,
      ),
    );

    final run = WorkflowRun(
      id: 'run-${1000 + state.workflowRuns.length + 1}',
      type: 'Warranty issuance',
      subjectLabel: '${product.brand} ${product.model} • $cleanSerial',
      outcome: 'success',
      startedAt: now,
      steps: steps,
    );
    final record = WarrantyRecord(
      id: warrantyId,
      manufacturerId: product.manufacturerId,
      retailerId: 'retV',
      retailerName: 'Metro Electronics',
      brand: product.brand,
      model: product.model,
      category: product.category,
      serialDisplay: cleanSerial,
      customerPhoneMasked: Formatters.maskPhone(customerPhone),
      purchaseOn: purchaseOn,
      warrantyMonths: product.defaultWarrantyMonths,
      expiresOn: expiresOn,
      status: StoredWarrantyStatus.active,
      verificationLevel: VerificationLevel.brandVerified,
      policyId: product.policyId,
      qrToken: 'TT-QR-${cleanSerial.replaceAll('-', '')}',
      history: [
        WarrantyHistoryEvent(
          type: 'Issued',
          at: now,
          detail: 'Issued by Metro Electronics (brand verified).',
        ),
      ],
    );
    state = state.copyWith(
      warranties: [record, ...state.warranties],
      workflowRuns: [run, ...state.workflowRuns],
      notifications: [
        NotificationItem(
          id: 'not-${state.notifications.length + 1}',
          title: 'New warranty added',
          body: '${product.brand} ${product.model} ($cleanSerial) added to wallet.',
          at: now,
        ),
        ...state.notifications,
      ],
      auditLogs: [
        AuditLogEntry(
          id: 'aud-${900 + state.auditLogs.length + 1}',
          actorRole: 'retailer',
          action: 'warranty.issued',
          subjectId: warrantyId,
          at: now,
        ),
        ...state.auditLogs,
      ],
    );
    return run;
  }

  WorkflowRun _recordFailedRun({
    required ProductRecord product,
    required String serial,
    required List<WorkflowStep> steps,
    required DateTime now,
  }) {
    final run = WorkflowRun(
      id: 'run-${1000 + state.workflowRuns.length + 1}',
      type: 'Warranty issuance',
      subjectLabel: '${product.brand} ${product.model} • $serial',
      outcome: 'rejected',
      startedAt: now,
      steps: steps,
    );
    state = state.copyWith(workflowRuns: [run, ...state.workflowRuns]);
    return run;
  }

  void decideAuthorisation(String authId, AuthorisationStatus status) {
    final today = Formatters.toIndiaDate(mockNowUtc);
    state = state.copyWith(
      authorisations: [
        for (final a in state.authorisations)
          if (a.id == authId) a.copyWith(status: status, decidedOn: today) else a,
      ],
      auditLogs: [
        AuditLogEntry(
          id: 'aud-${900 + state.auditLogs.length + 1}',
          actorRole: 'manufacturer',
          action: 'authorisation.${status.name}',
          subjectId: authId,
          at: mockNowUtc,
        ),
        ...state.auditLogs,
      ],
    );
  }

  void requestAuthorisation({
    required String manufacturerId,
    required String manufacturerName,
    required List<String> categories,
  }) {
    final id = 'auth-0${state.authorisations.length + 1}';
    state = state.copyWith(
      authorisations: [
        AuthorisationRecord(
          id: id,
          manufacturerId: manufacturerId,
          manufacturerName: manufacturerName,
          retailerId: 'retV',
          retailerName: 'Metro Electronics',
          categories: categories,
          status: AuthorisationStatus.requested,
          decidedOn: Formatters.toIndiaDate(mockNowUtc),
        ),
        ...state.authorisations,
      ],
    );
  }

  void decideBusiness(String businessId, BusinessStatus status) {
    state = state.copyWith(
      businesses: [
        for (final b in state.businesses)
          if (b.id == businessId) b.copyWith(status: status) else b,
      ],
      auditLogs: [
        AuditLogEntry(
          id: 'aud-${900 + state.auditLogs.length + 1}',
          actorRole: 'admin',
          action: 'business.${status.name}',
          subjectId: businessId,
          at: mockNowUtc,
        ),
        ...state.auditLogs,
      ],
    );
  }

  void updateClaimStatus(String claimId, ClaimStatus status) {
    state = state.copyWith(
      claims: [
        for (final c in state.claims)
          if (c.id == claimId) c.copyWith(status: status) else c,
      ],
      notifications: [
        NotificationItem(
          id: 'not-${state.notifications.length + 1}',
          title: 'Claim status updated',
          body: 'Claim $claimId is now ${status.name}.',
          at: mockNowUtc,
        ),
        ...state.notifications,
      ],
      auditLogs: [
        AuditLogEntry(
          id: 'aud-${900 + state.auditLogs.length + 1}',
          actorRole: 'manufacturer',
          action: 'claim.${status.name}',
          subjectId: claimId,
          at: mockNowUtc,
        ),
        ...state.auditLogs,
      ],
    );
  }

  void markNotificationRead(String id) {
    state = state.copyWith(
      notifications: [
        for (final n in state.notifications)
          if (n.id == id) n.copyWith(isRead: true) else n,
      ],
    );
  }

  void markAllNotificationsRead() {
    state = state.copyWith(
      notifications: [
        for (final n in state.notifications) n.copyWith(isRead: true),
      ],
    );
  }

  /// Hydrates app state with role-scoped live Firestore records after sign-in.
  void applyLiveSnapshot(LiveSyncSnapshot snapshot) {
    state = state.copyWith(
      warranties: snapshot.warranties ?? state.warranties,
      products: snapshot.products ?? state.products,
      authorisations: snapshot.authorisations ?? state.authorisations,
      claims: snapshot.claims ?? state.claims,
      workflowRuns: snapshot.workflowRuns ?? state.workflowRuns,
      businesses: snapshot.businesses ?? state.businesses,
      flags: snapshot.flags ?? state.flags,
      auditLogs: snapshot.auditLogs ?? state.auditLogs,
      notifications: snapshot.notifications ?? state.notifications,
      isLiveMode: true,
    );
  }

  /// Syncs live Firestore collections for [session] and switches `isLiveMode` on.
  Future<void> syncLiveSession(AuthSession session) async {
    final controller = ref.read(liveSyncControllerProvider);
    final snapshot = await controller.fetchSnapshotForSession(session);
    applyLiveSnapshot(snapshot);
  }

  /// Resets back to the local fallback dataset on sign-out.
  void resetToLocalDefaults() {
    state = build();
  }

  bool get _hasLiveSession =>
      state.isLiveMode && ref.read(activeAuthSessionProvider) != null;

  Future<void> _refreshIfLive() async {
    final session = ref.read(activeAuthSessionProvider);
    if (session != null && state.isLiveMode) {
      await syncLiveSession(session);
    }
  }

  /// Adds a customer warranty via `/api/addCustomerWarranty` when live.
  Future<void> addCustomerWarrantyLive({
    required String brand,
    required String model,
    required String category,
    required String serialNumber,
    required String purchaseOn,
    required int warrantyMonths,
  }) async {
    if (!_hasLiveSession) {
      addCustomerWarranty(
        brand: brand,
        model: model,
        category: category,
        serialNumber: serialNumber,
        purchaseOn: purchaseOn,
        warrantyMonths: warrantyMonths,
      );
      return;
    }
    await ref.read(liveSyncControllerProvider).addCustomerWarranty(
          brand: brand.trim(),
          model: model.trim(),
          serialNumber: serialNumber.trim(),
          purchaseOn: purchaseOn.trim(),
          warrantyMonths: warrantyMonths,
        );
    await _refreshIfLive();
  }

  /// Purchases a test-mode renewal via `/api/purchaseRenewal` when live.
  Future<void> renewWarrantyLive({
    required String warrantyId,
    required RenewalPlan plan,
  }) async {
    if (!_hasLiveSession) {
      renewWarranty(warrantyId: warrantyId, plan: plan);
      return;
    }
    final requestId =
        'ren-$warrantyId-${plan.planId}-${DateTime.now().millisecondsSinceEpoch}';
    await ref.read(liveSyncControllerProvider).purchaseRenewal(
          requestId: requestId,
          warrantyId: warrantyId,
          planId: plan.planId,
          testPaymentToken: 'test-token-ok',
        );
    await _refreshIfLive();
  }

  /// Issues a warranty through `/api/issueWarranty` when live (9-step workflow).
  Future<WorkflowRun> issueWarrantyLive({
    required String customerPhone,
    required ProductRecord product,
    required String rawSerial,
    required String purchaseOn,
  }) async {
    if (!_hasLiveSession) {
      return issueWarranty(
        customerPhone: customerPhone,
        product: product,
        rawSerial: rawSerial,
        purchaseOn: purchaseOn,
      );
    }
    final idempotencyKey =
        'iss-${product.productId}-${DateTime.now().millisecondsSinceEpoch}';
    final res = await ref.read(liveSyncControllerProvider).issueWarranty(
          customerPhone: customerPhone.trim(),
          productId: product.productId,
          serialNumber: rawSerial.trim(),
          purchaseOn: purchaseOn.trim(),
          idempotencyKey: idempotencyKey,
        );
    await _refreshIfLive();

    final rawSteps = (res['steps'] as List?) ?? const [];
    final now = DateTime.now().toUtc();
    return WorkflowRun(
      id: (res['workflowRunId'] ?? res['warrantyId'] ?? idempotencyKey)
          .toString(),
      type: 'issue_warranty',
      subjectLabel: '${product.brand} ${product.model} ($rawSerial)',
      outcome: (res['outcome'] ?? 'success').toString(),
      startedAt: now,
      steps: [
        for (final step in rawSteps.whereType<Map>())
          WorkflowStep(
            name: (step['name'] ?? 'step').toString(),
            status: step['status'] == 'failed'
                ? WorkflowStepStatus.failed
                : step['status'] == 'skipped'
                    ? WorkflowStepStatus.skipped
                    : WorkflowStepStatus.ok,
            detail: (step['detail'] ?? '').toString(),
            at: now,
          ),
      ],
    );
  }

  /// Creates an advisory claim draft via `/api/startClaimDraft` when live.
  /// Returns `(draft, serverDraftId, confirmationToken)` for explicit submit.
  Future<({ClaimRecord draft, String? draftId, String? confirmationToken})>
      startClaimDraftLive({
    required WarrantyRecord warranty,
    required String description,
  }) async {
    if (!_hasLiveSession) {
      return (
        draft: buildClaimDraft(warranty: warranty, description: description),
        draftId: null,
        confirmationToken: null,
      );
    }
    final res = await ref.read(liveSyncControllerProvider).startClaimDraft(
          warrantyId: warranty.id,
          description: description.trim(),
        );
    final rawClauses = (res['matchedClauses'] as List?) ?? const [];
    final clauses = rawClauses.whereType<Map>().map((c) {
      final cm = c.cast<String, Object?>();
      return PolicyClause(
        id: (cm['id'] ?? '').toString(),
        heading: (cm['heading'] ?? 'Policy Clause').toString(),
        text: (cm['text'] ?? '').toString(),
      );
    }).toList();
    final category = switch (res['suggestedCategory']) {
      'manufacturing_defect' => ClaimCategory.manufacturingDefect,
      'accidental_damage' => ClaimCategory.accidentalDamage,
      'installation_issue' => ClaimCategory.installationIssue,
      'wear_and_tear' => ClaimCategory.wearAndTear,
      _ => ClaimCategory.outOfScope,
    };
    final draftId = res['draftId']?.toString();
    final confirmationToken = res['confirmationToken']?.toString();

    return (
      draft: ClaimRecord(
        id: draftId ?? 'draft-live',
        warrantyId: warranty.id,
        productLabel: '${warranty.brand} ${warranty.model}',
        brand: warranty.brand,
        description: description.trim(),
        status: ClaimStatus.submitted,
        suggestedCategory: category,
        needsHumanReview: res['needsHumanReview'] == true,
        createdAt: DateTime.now().toUtc(),
        explanation: ExplanationRecord(
          id: (res['explanationId'] ?? draftId ?? 'exp-live').toString(),
          factsUsed: [
            ExplanationFact(key: 'warranty_id', value: warranty.id),
            ExplanationFact(
              key: 'suggested_category',
              value: (res['suggestedCategory'] ?? 'out_of_scope').toString(),
            ),
          ],
          clausesUsed: clauses,
          reasoningSteps: const [
            'Draft generated live on server; advisory only.',
            'Requires explicit user confirmation token to submit.',
          ],
          advisory: true,
          promptVersion: 'claim-draft.v1',
        ),
      ),
      draftId: draftId,
      confirmationToken: confirmationToken,
    );
  }

  /// Submits a confirmed claim draft via `/api/submitClaim` when live.
  Future<String> submitClaimLive({
    required ClaimRecord draft,
    String? draftId,
    String? confirmationToken,
  }) async {
    if (!_hasLiveSession || draftId == null || confirmationToken == null) {
      submitClaim(draft);
      return draft.id;
    }
    final res = await ref.read(liveSyncControllerProvider).submitClaim(
          draftId: draftId,
          confirmationToken: confirmationToken,
        );
    await _refreshIfLive();
    return (res['claimId'] ?? draft.id).toString();
  }

  /// Exports customer data via `/api/exportMyData` when live (DPDP).
  Future<String> exportMyDataLive() async {
    if (!_hasLiveSession) return buildDataExportJson();
    final res = await ref.read(liveSyncControllerProvider).exportMyData();
    return const JsonEncoder.withIndent('  ').convert(res['data'] ?? res);
  }

  /// Deletes & anonymises customer data via `/api/deleteMyData` when live (DPDP).
  Future<void> deletePersonalDataLive() async {
    if (!_hasLiveSession) {
      deletePersonalData();
      return;
    }
    await ref.read(liveSyncControllerProvider).deleteMyData();
    resetToLocalDefaults();
  }

  Future<void> _defaultRemoteCommit(Future<void> Function() call) async {
    if (!state.isLiveMode || ref.read(activeAuthSessionProvider) == null) return;
    await call();
  }

  /// Optimistically marks one notification read; rolls back if [remoteCommit] fails.
  Future<bool> markNotificationReadOptimistic(
    String id, {
    Future<void> Function()? remoteCommit,
    void Function(Object error)? onError,
  }) {
    final controller = ref.read(liveSyncControllerProvider);
    return runOptimistic<MockAppState>(
      previous: state,
      apply: () => markNotificationRead(id),
      commit: remoteCommit ??
          () => _defaultRemoteCommit(() => controller.markNotificationRead(id)),
      rollback: (prev) => state = prev,
      onError: onError,
    );
  }

  /// Optimistically marks all notifications read; rolls back if [remoteCommit] fails.
  Future<bool> markAllNotificationsReadOptimistic({
    Future<void> Function()? remoteCommit,
    void Function(Object error)? onError,
  }) {
    return runOptimistic<MockAppState>(
      previous: state,
      apply: markAllNotificationsRead,
      commit: remoteCommit ?? () async {},
      rollback: (prev) => state = prev,
      onError: onError,
    );
  }

  /// Optimistically resolves a flag; rolls back if [remoteCommit] fails.
  Future<bool> resolveFlagOptimistic(
    String flagId, {
    Future<void> Function()? remoteCommit,
    void Function(Object error)? onError,
  }) {
    return runOptimistic<MockAppState>(
      previous: state,
      apply: () => resolveFlag(flagId),
      commit: remoteCommit ?? () async {},
      rollback: (prev) => state = prev,
      onError: onError,
    );
  }

  /// Optimistically updates claim status; rolls back if [remoteCommit] fails.
  Future<bool> updateClaimStatusOptimistic(
    String claimId,
    ClaimStatus status, {
    Future<void> Function()? remoteCommit,
    void Function(Object error)? onError,
  }) {
    final controller = ref.read(liveSyncControllerProvider);
    return runOptimistic<MockAppState>(
      previous: state,
      apply: () => updateClaimStatus(claimId, status),
      commit: remoteCommit ??
          () => _defaultRemoteCommit(
                () => controller.updateClaimStatus(
                  claimId: claimId,
                  status: status,
                ),
              ),
      rollback: (prev) => state = prev,
      onError: onError,
    );
  }

  /// Optimistically decides retailer authorisation; rolls back on error.
  Future<bool> decideAuthorisationOptimistic(
    String authId,
    AuthorisationStatus status, {
    Future<void> Function()? remoteCommit,
    void Function(Object error)? onError,
  }) {
    final controller = ref.read(liveSyncControllerProvider);
    return runOptimistic<MockAppState>(
      previous: state,
      apply: () => decideAuthorisation(authId, status),
      commit: remoteCommit ??
          () => _defaultRemoteCommit(
                () => controller.decideAuthorisation(
                  authId: authId,
                  status: status,
                ),
              ),
      rollback: (prev) => state = prev,
      onError: onError,
    );
  }

  /// Optimistically verifies/rejects/suspends a business; rolls back on error.
  Future<bool> decideBusinessOptimistic(
    String businessId,
    BusinessStatus status, {
    Future<void> Function()? remoteCommit,
    void Function(Object error)? onError,
  }) {
    final target = state.businesses.where((b) => b.id == businessId).firstOrNull;
    final controller = ref.read(liveSyncControllerProvider);
    return runOptimistic<MockAppState>(
      previous: state,
      apply: () => decideBusiness(businessId, status),
      commit: remoteCommit ??
          () => _defaultRemoteCommit(() async {
                if (target == null) return;
                await controller.decideBusiness(
                  business: target,
                  status: status,
                );
              }),
      rollback: (prev) => state = prev,
      onError: onError,
    );
  }

  void deleteWarranty(String warrantyId) {
    state = state.copyWith(
      warranties: state.warranties.where((w) => w.id != warrantyId).toList(),
      auditLogs: [
        AuditLogEntry(
          id: 'aud-${900 + state.auditLogs.length + 1}',
          actorRole: 'customer',
          action: 'warranty.deleted_uploaded',
          subjectId: warrantyId,
          at: mockNowUtc,
        ),
        ...state.auditLogs,
      ],
    );
  }

  void addProduct({
    required String brand,
    required String model,
    required String category,
    required int defaultWarrantyMonths,
    required String serialFormat,
    required String serialHint,
  }) {
    final id = 'prod-${state.products.length + 1}';
    final product = ProductRecord(
      productId: id,
      manufacturerId: 'mfgA',
      brand: brand.trim(),
      model: model.trim(),
      category: category,
      defaultWarrantyMonths: defaultWarrantyMonths,
      serialFormat: serialFormat.trim().isEmpty
          ? r'^[A-Z]{2}-\d{6}$'
          : serialFormat.trim(),
      serialHint: serialHint.trim().isEmpty ? 'AS-123456' : serialHint.trim(),
      policyId: 'polWM',
    );
    state = state.copyWith(
      products: [product, ...state.products],
      auditLogs: [
        AuditLogEntry(
          id: 'aud-${900 + state.auditLogs.length + 1}',
          actorRole: 'manufacturer',
          action: 'product.registered',
          subjectId: id,
          at: mockNowUtc,
        ),
        ...state.auditLogs,
      ],
    );
  }

  void addPlan({
    required String name,
    required String category,
    required int addMonths,
    required int pricePaise,
  }) {
    final id = 'plan-${state.plans.length + 1}';
    final plan = RenewalPlan(
      planId: id,
      manufacturerId: 'mfgA',
      name: name.trim(),
      category: category,
      addMonths: addMonths,
      pricePaise: pricePaise,
      windowDaysBeforeExpiry: 60,
      windowDaysAfterExpiry: 30,
    );
    state = state.copyWith(
      plans: [plan, ...state.plans],
      auditLogs: [
        AuditLogEntry(
          id: 'aud-${900 + state.auditLogs.length + 1}',
          actorRole: 'manufacturer',
          action: 'plan.created',
          subjectId: id,
          at: mockNowUtc,
        ),
        ...state.auditLogs,
      ],
    );
  }

  void resolveFlag(String flagId) {
    state = state.copyWith(
      flags: state.flags.where((f) => f.id != flagId).toList(),
      auditLogs: [
        AuditLogEntry(
          id: 'aud-${900 + state.auditLogs.length + 1}',
          actorRole: 'admin',
          action: 'flag.resolved',
          subjectId: flagId,
          at: mockNowUtc,
        ),
        ...state.auditLogs,
      ],
    );
  }

  void clearChat(String warrantyId) {
    final next = Map<String, List<AssistantMessage>>.from(
      state.messagesByWarranty,
    )..remove(warrantyId);
    state = state.copyWith(messagesByWarranty: next);
  }

  void deletePersonalData() {
    state = state.copyWith(
      warranties: state.warranties
          .where((w) => w.verificationLevel != VerificationLevel.customerUploaded)
          .toList(),
      notifications: const [],
      messagesByWarranty: const {},
      auditLogs: [
        AuditLogEntry(
          id: 'aud-${900 + state.auditLogs.length + 1}',
          actorRole: 'customer',
          action: 'privacy.data_deleted_local',
          subjectId: 'cust-0001',
          at: mockNowUtc,
        ),
        ...state.auditLogs,
      ],
    );
  }

  String buildDataExportJson() {
    final payload = {
      'exported_at': mockNowUtc.toIso8601String(),
      'account': '+91 ******0001',
      'consent_notice': 'v1.0',
      'warranties': [
        for (final w in state.warranties)
          {
            'id': w.id,
            'brand': w.brand,
            'model': w.model,
            'serial': w.serialDisplay,
            'expires_on': w.expiresOn,
            'verification': w.verificationLevel.name,
          },
      ],
      'claims_count': state.claims.length,
      'notifications_count': state.notifications.length,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Generates a grounded mock claim draft (advisory only; requires confirmation).
  ClaimRecord buildClaimDraft({
    required WarrantyRecord warranty,
    required String description,
  }) {
    final lower = description.toLowerCase();
    final policy = MockDataset.policyById(warranty.policyId) ?? MockDataset.policies.first;
    final daysLeft = Formatters.daysUntil(warranty.expiresOn, mockNowUtc);
    final expired = daysLeft < 0;

    ClaimCategory category = ClaimCategory.manufacturingDefect;
    List<PolicyClause> matched = [policy.clauses.first];
    var needsReview = expired;

    if (lower.contains('water') || lower.contains('liquid') || lower.contains('spill')) {
      category = ClaimCategory.accidentalDamage;
      matched = policy.clauses.where((c) => c.isExclusion).take(1).toList();
      needsReview = true;
    } else if (lower.contains('drop') || lower.contains('crack') || lower.contains('dent')) {
      category = ClaimCategory.accidentalDamage;
      matched = policy.clauses.where((c) => c.isExclusion).take(1).toList();
      needsReview = true;
    } else if (lower.contains('install')) {
      category = ClaimCategory.installationIssue;
      needsReview = true;
    } else if (lower.contains('battery') || lower.contains('cable')) {
      category = ClaimCategory.wearAndTear;
      needsReview = true;
    }

    if (matched.isEmpty) {
      matched = [policy.clauses.first];
    }

    return ClaimRecord(
      id: 'clm-2026-010${state.claims.length + 1}',
      warrantyId: warranty.id,
      productLabel: '${warranty.brand} ${warranty.model}',
      brand: warranty.brand,
      description: description.trim(),
      status: ClaimStatus.submitted,
      suggestedCategory: category,
      needsHumanReview: needsReview,
      createdAt: mockNowUtc,
      explanation: ExplanationRecord(
        id: 'exp-draft-${state.claims.length + 1}',
        factsUsed: [
          ExplanationFact(key: 'warranty_id', value: warranty.id),
          ExplanationFact(key: 'expires_on', value: warranty.expiresOn),
          ExplanationFact(
            key: 'expiry_check',
            value: expired ? 'Outside active period (flagged)' : 'Inside active period',
          ),
        ],
        clausesUsed: matched,
        reasoningSteps: [
          expired
              ? 'Warranty expired on ${Formatters.formatIndiaDate(warranty.expiresOn)}; flagged for human review.'
              : 'Warranty is active until ${Formatters.formatIndiaDate(warranty.expiresOn)}.',
          'Matched clause ${matched.first.id} (${matched.first.heading}).',
          'Advisory category suggested; TrustTag never rejects or approves claims.',
        ],
        advisory: true,
        promptVersion: 'claim-draft.v1',
      ),
    );
  }

  void submitClaim(ClaimRecord draft) {
    state = state.copyWith(
      claims: [draft, ...state.claims],
      notifications: [
        NotificationItem(
          id: 'not-${state.notifications.length + 1}',
          title: 'Claim submitted',
          body: 'Routed to ${draft.brand} for review (${draft.id}).',
          at: mockNowUtc,
        ),
        ...state.notifications,
      ],
      auditLogs: [
        AuditLogEntry(
          id: 'aud-${900 + state.auditLogs.length + 1}',
          actorRole: 'customer',
          action: 'claim.submitted',
          subjectId: draft.id,
          at: mockNowUtc,
        ),
        ...state.auditLogs,
      ],
    );
  }

  /// Appends a grounded policy Q&A exchange to the assistant chat for a warranty.
  /// Uses the in-memory TTL cache (matching the backend Redis key shape).
  void askAssistant({
    required WarrantyRecord warranty,
    required String question,
  }) {
    final existing = state.messagesByWarranty[warranty.id] ?? const [];
    final userMsg = AssistantMessage(
      id: 'm-${existing.length + 1}',
      isUser: true,
      text: question.trim(),
    );

    if (state.isLiveMode && ref.read(activeAuthSessionProvider) != null) {
      final replyId = 'm-${existing.length + 2}';
      state = state.copyWith(
        messagesByWarranty: {
          ...state.messagesByWarranty,
          warranty.id: [...existing, userMsg],
        },
      );
      ref
          .read(liveSyncControllerProvider)
          .askAssistant(
            warranty: warranty,
            question: question.trim(),
            replyId: replyId,
          )
          .then((reply) {
        final current = state.messagesByWarranty[warranty.id] ?? const [];
        state = state.copyWith(
          messagesByWarranty: {
            ...state.messagesByWarranty,
            warranty.id: [...current, reply],
          },
        );
      }).catchError((Object _) {
        final current = state.messagesByWarranty[warranty.id] ?? const [];
        state = state.copyWith(
          messagesByWarranty: {
            ...state.messagesByWarranty,
            warranty.id: [
              ...current,
              AssistantMessage(
                id: replyId,
                isUser: false,
                refused: true,
                text:
                    'Could not reach the TrustTag AI assistant right now. Please check the API server and try again.',
              ),
            ],
          },
        );
      });
      return;
    }

    final policy =
        MockDataset.policyById(warranty.policyId) ?? MockDataset.policies.first;
    final cache = ref.read(assistantReplyCacheProvider);
    final cacheKey = AppCacheKeys.policyAnswerKey(
      policyId: policy.policyId,
      policyVersion: policy.version,
      question: question,
    );

    final AssistantMessage cachedReply = cache.getOrLoad(
      cacheKey,
      AppCacheTtl.policyAnswer,
      () {
        final lower = question.toLowerCase();
        final matched = policy.clauses.where((clause) {
          if (lower.contains('water') ||
              lower.contains('liquid') ||
              lower.contains('spill')) {
            return clause.id == '2.1';
          }
          if (lower.contains('surge') ||
              lower.contains('voltage') ||
              lower.contains('power')) {
            return clause.id == '2.3';
          }
          if (lower.contains('crack') ||
              lower.contains('drop') ||
              lower.contains('physical')) {
            return clause.id == '2.2' || clause.id == '2.1';
          }
          if (lower.contains('motor') || lower.contains('compressor')) {
            return clause.id == '1.2' || clause.id == '1.1';
          }
          if (lower.contains('cover') ||
              lower.contains('claim') ||
              lower.contains('how')) {
            return clause.id == '1.1' || clause.id == '3.1';
          }
          return false;
        }).toList();

        if (matched.isEmpty) {
          return AssistantMessage(
            id: 'm-tpl-refused',
            isUser: false,
            refused: true,
            text:
                'I could not find this in the ${policy.title}. Please contact the authorised ${warranty.brand} service centre for an official answer.',
            explanation: ExplanationRecord(
              id: 'exp-qa-tpl',
              factsUsed: [
                ExplanationFact(
                  key: 'policy',
                  value: '${policy.policyId} v${policy.version}',
                ),
                const ExplanationFact(key: 'matched_clauses', value: '0'),
              ],
              clausesUsed: const [],
              reasoningSteps: const [
                'Searched policy clauses for matching terms.',
                'No supporting clause was found, so the assistant refused instead of guessing.',
              ],
              advisory: true,
              promptVersion: 'policy-answer.v1',
            ),
          );
        }

        final first = matched.first;
        return AssistantMessage(
          id: 'm-tpl-answer',
          isUser: false,
          clauseIds: matched.map((c) => c.id).toList(),
          text:
              'According to clause ${first.id} (${first.heading}): ${first.text} A person at ${warranty.brand} makes the final decision on any claim.',
          explanation: ExplanationRecord(
            id: 'exp-qa-tpl',
            factsUsed: [
              ExplanationFact(
                key: 'product',
                value: '${warranty.brand} ${warranty.model}',
              ),
              ExplanationFact(key: 'expires_on', value: warranty.expiresOn),
              ExplanationFact(
                key: 'policy',
                value: '${policy.policyId} v${policy.version}',
              ),
            ],
            clausesUsed: matched,
            reasoningSteps: [
              'Retrieved ${matched.length} matching clause(s) from ${policy.title}.',
              'Answer cites only the retrieved clause IDs (${matched.map((c) => c.id).join(', ')}).',
            ],
            advisory: true,
            promptVersion: 'policy-answer.v1',
          ),
        );
      },
    );

    final reply = AssistantMessage(
      id: 'm-${existing.length + 2}',
      isUser: false,
      refused: cachedReply.refused,
      clauseIds: cachedReply.clauseIds,
      text: cachedReply.text,
      explanation: cachedReply.explanation,
    );

    state = state.copyWith(
      messagesByWarranty: {
        ...state.messagesByWarranty,
        warranty.id: [...existing, userMsg, reply],
      },
    );
  }
}

final assistantReplyCacheProvider =
    Provider<TtlMemoryCache<String, AssistantMessage>>((ref) {
  return TtlMemoryCache<String, AssistantMessage>(
    maxEntries: 64,
    clock: () => mockNowUtc,
  );
});

class WalletLoadingNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setLoading(bool value) => state = value;
}

/// Toggleable loading state used to display skeleton loaders while fetching.
final walletLoadingProvider =
    NotifierProvider<WalletLoadingNotifier, bool>(WalletLoadingNotifier.new);

final mockAppProvider =
    NotifierProvider<MockAppNotifier, MockAppState>(MockAppNotifier.new);
