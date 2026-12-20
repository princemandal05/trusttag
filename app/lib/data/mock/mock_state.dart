import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/formatters.dart';
import '../models/trusttag_models.dart';
import 'mock_dataset.dart';

/// Local interactive state for the frontend-first clickable prototype.
/// No writes go to Firebase until backend phases are wired in.
class MockAppState {
  const MockAppState({
    required this.warranties,
    required this.authorisations,
    required this.claims,
    required this.workflowRuns,
    required this.businesses,
    required this.flags,
    required this.auditLogs,
    required this.notifications,
    required this.messagesByWarranty,
  });

  final List<WarrantyRecord> warranties;
  final List<AuthorisationRecord> authorisations;
  final List<ClaimRecord> claims;
  final List<WorkflowRun> workflowRuns;
  final List<BusinessAccount> businesses;
  final List<FlagRecord> flags;
  final List<AuditLogEntry> auditLogs;
  final List<NotificationItem> notifications;
  final Map<String, List<AssistantMessage>> messagesByWarranty;

  MockAppState copyWith({
    List<WarrantyRecord>? warranties,
    List<AuthorisationRecord>? authorisations,
    List<ClaimRecord>? claims,
    List<WorkflowRun>? workflowRuns,
    List<BusinessAccount>? businesses,
    List<FlagRecord>? flags,
    List<AuditLogEntry>? auditLogs,
    List<NotificationItem>? notifications,
    Map<String, List<AssistantMessage>>? messagesByWarranty,
  }) {
    return MockAppState(
      warranties: warranties ?? this.warranties,
      authorisations: authorisations ?? this.authorisations,
      claims: claims ?? this.claims,
      workflowRuns: workflowRuns ?? this.workflowRuns,
      businesses: businesses ?? this.businesses,
      flags: flags ?? this.flags,
      auditLogs: auditLogs ?? this.auditLogs,
      notifications: notifications ?? this.notifications,
      messagesByWarranty: messagesByWarranty ?? this.messagesByWarranty,
    );
  }
}

class MockAppNotifier extends Notifier<MockAppState> {
  @override
  MockAppState build() {
    return MockAppState(
      warranties: MockDataset.warranties,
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

    final duplicate = state.warranties.any(
      (w) =>
          w.manufacturerId == product.manufacturerId &&
          Formatters.normaliseSerial(w.serialDisplay) == cleanSerial,
    );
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

    final policy = MockDataset.policyById(warranty.policyId) ?? MockDataset.policies.first;
    final lower = question.toLowerCase();
    final matched = policy.clauses.where((clause) {
      if (lower.contains('water') || lower.contains('liquid') || lower.contains('spill')) {
        return clause.id == '2.1';
      }
      if (lower.contains('surge') || lower.contains('voltage') || lower.contains('power')) {
        return clause.id == '2.3';
      }
      if (lower.contains('crack') || lower.contains('drop') || lower.contains('physical')) {
        return clause.id == '2.2' || clause.id == '2.1';
      }
      if (lower.contains('motor') || lower.contains('compressor')) {
        return clause.id == '1.2' || clause.id == '1.1';
      }
      if (lower.contains('cover') || lower.contains('claim') || lower.contains('how')) {
        return clause.id == '1.1' || clause.id == '3.1';
      }
      return false;
    }).toList();

    final AssistantMessage reply;
    if (matched.isEmpty) {
      reply = AssistantMessage(
        id: 'm-${existing.length + 2}',
        isUser: false,
        refused: true,
        text:
            'I could not find this in the ${policy.title}. Please contact the authorised ${warranty.brand} service centre for an official answer.',
        explanation: ExplanationRecord(
          id: 'exp-qa-${existing.length + 2}',
          factsUsed: [
            ExplanationFact(key: 'policy', value: '${policy.policyId} v${policy.version}'),
            ExplanationFact(key: 'matched_clauses', value: '0'),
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
    } else {
      final first = matched.first;
      reply = AssistantMessage(
        id: 'm-${existing.length + 2}',
        isUser: false,
        clauseIds: matched.map((c) => c.id).toList(),
        text:
            'According to clause ${first.id} (${first.heading}): ${first.text} A person at ${warranty.brand} makes the final decision on any claim.',
        explanation: ExplanationRecord(
          id: 'exp-qa-${existing.length + 2}',
          factsUsed: [
            ExplanationFact(key: 'product', value: '${warranty.brand} ${warranty.model}'),
            ExplanationFact(key: 'expires_on', value: warranty.expiresOn),
            ExplanationFact(key: 'policy', value: '${policy.policyId} v${policy.version}'),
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
    }

    state = state.copyWith(
      messagesByWarranty: {
        ...state.messagesByWarranty,
        warranty.id: [...existing, userMsg, reply],
      },
    );
  }
}

final mockAppProvider =
    NotifierProvider<MockAppNotifier, MockAppState>(MockAppNotifier.new);
