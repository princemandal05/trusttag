import '../../core/utils/formatters.dart';
import '../models/trusttag_models.dart';

/// Fixed clock for deterministic mock dates across the frontend prototype.
final DateTime mockNowUtc = DateTime.utc(2026, 12, 20, 9, 0);

class MockDataset {
  const MockDataset._();

  static final List<WarrantyPolicy> policies = [
    const WarrantyPolicy(
      policyId: 'polWM',
      manufacturerId: 'mfgA',
      category: 'washing_machine',
      version: 1,
      title: 'Aster Washing Machine Warranty v1',
      claimProcedure:
          'Keep the invoice and serial number ready. Submit a request through the manufacturer service desk with photos of the fault.',
      clauses: [
        PolicyClause(
          id: '1.1',
          heading: 'Standard coverage',
          text:
              'Covers manufacturing defects in the motor, control board, and drum assembly under normal household use for 24 months.',
        ),
        PolicyClause(
          id: '1.2',
          heading: 'Extended motor protection',
          text:
              'Inverter drive motors are covered for parts only up to 5 years when installed by an authorised technician.',
        ),
        PolicyClause(
          id: '2.1',
          heading: 'Liquid and moisture damage',
          text:
              'Damage to the control panel caused by water spillage, flooding, or high external moisture is excluded.',
          isExclusion: true,
        ),
        PolicyClause(
          id: '2.2',
          heading: 'Physical and transit damage',
          text:
              'Dents, cracked doors, drops, or damage during relocation are not covered under standard warranty.',
          isExclusion: true,
        ),
        PolicyClause(
          id: '2.3',
          heading: 'Power surge exclusion',
          text:
              'Failures caused by unstable voltage or lightning surges without a surge protector are excluded.',
          isExclusion: true,
        ),
        PolicyClause(
          id: '3.1',
          heading: 'Claim verification',
          text:
              'Inspection is performed by an Aster service engineer. The manufacturer makes the final coverage decision.',
        ),
      ],
    ),
    const WarrantyPolicy(
      policyId: 'polTV',
      manufacturerId: 'mfgL',
      category: 'television',
      version: 1,
      title: 'Lumen Smart TV Warranty v1',
      claimProcedure:
          'Share the panel serial number and a short photo of the display fault for engineer review.',
      clauses: [
        PolicyClause(
          id: '1.1',
          heading: 'Panel and board coverage',
          text:
              'Covers internal display panel defects, audio drivers, and mainboard faults during the active term.',
        ),
        PolicyClause(
          id: '2.1',
          heading: 'Screen cracks and impact',
          text:
              'Cracked screens, liquid contact, and accidental wall-mount falls are excluded from coverage.',
          isExclusion: true,
        ),
        PolicyClause(
          id: '3.1',
          heading: 'Service inspection',
          text:
              'Authorised technicians inspect the unit on site. Coverage approval rests solely with Lumen.',
        ),
      ],
    ),
    const WarrantyPolicy(
      policyId: 'polLP',
      manufacturerId: 'mfgN',
      category: 'laptop',
      version: 1,
      title: 'NovaTech Laptop Warranty v1',
      claimProcedure:
          'Back up personal data before submitting your laptop to an authorised NovaTech service centre.',
      clauses: [
        PolicyClause(
          id: '1.1',
          heading: 'Hardware defect coverage',
          text:
              'Covers motherboard, keyboard, display hinge defects, and internal SSD failures during normal use.',
        ),
        PolicyClause(
          id: '2.1',
          heading: 'Battery wear and consumables',
          text:
              'Gradual battery capacity reduction and external charger cables are excluded after 6 months.',
          isExclusion: true,
        ),
        PolicyClause(
          id: '2.2',
          heading: 'Accidental spills',
          text:
              'Liquid spills and chassis impact damage are excluded unless covered by a separate care plan.',
          isExclusion: true,
        ),
      ],
    ),
    const WarrantyPolicy(
      policyId: 'polRF',
      manufacturerId: 'mfgV',
      category: 'refrigerator',
      version: 1,
      title: 'Volta Refrigerator Warranty v1',
      claimProcedure:
          'Provide the compressor serial sticker and invoice to schedule a technician visit.',
      clauses: [
        PolicyClause(
          id: '1.1',
          heading: 'Cooling system coverage',
          text:
              'Covers sealed cooling system leaks, thermostat defects, and fan motor faults during the warranty period.',
        ),
        PolicyClause(
          id: '1.2',
          heading: 'Compressor coverage',
          text:
              'Inverter compressor replacement is covered for parts for an additional extended period per plan terms.',
        ),
        PolicyClause(
          id: '2.1',
          heading: 'Commercial use exclusion',
          text:
              'Units operated in shops or commercial kitchens are not covered under domestic warranty terms.',
          isExclusion: true,
        ),
      ],
    ),
  ];

  static final List<ProductRecord> products = [
    const ProductRecord(
      productId: 'prodWM',
      manufacturerId: 'mfgA',
      brand: 'Aster',
      model: 'AW-7 Washing Machine',
      category: 'washing_machine',
      defaultWarrantyMonths: 24,
      serialFormat: r'^AS-[0-9]{6}$',
      serialHint: 'AS-123456',
      policyId: 'polWM',
    ),
    const ProductRecord(
      productId: 'prodTV',
      manufacturerId: 'mfgL',
      brand: 'Lumen',
      model: 'L55 Ultra 4K TV',
      category: 'television',
      defaultWarrantyMonths: 12,
      serialFormat: r'^LM-[0-9]{6}$',
      serialHint: 'LM-440218',
      policyId: 'polTV',
    ),
    const ProductRecord(
      productId: 'prodLP',
      manufacturerId: 'mfgN',
      brand: 'NovaTech',
      model: 'NovaBook Air 14',
      category: 'laptop',
      defaultWarrantyMonths: 12,
      serialFormat: r'^NT-[A-Z]{2}[0-9]{4}$',
      serialHint: 'NT-AB1024',
      policyId: 'polLP',
    ),
    const ProductRecord(
      productId: 'prodRF',
      manufacturerId: 'mfgV',
      brand: 'Volta',
      model: 'V-Chill 260L Fridge',
      category: 'refrigerator',
      defaultWarrantyMonths: 24,
      serialFormat: r'^VT-[0-9]{6}$',
      serialHint: 'VT-881209',
      policyId: 'polRF',
    ),
  ];

  static final List<RenewalPlan> plans = [
    const RenewalPlan(
      planId: 'planExt12WM',
      manufacturerId: 'mfgA',
      category: 'washing_machine',
      name: 'Aster Care +12 Months',
      addMonths: 12,
      pricePaise: 149900,
      windowDaysBeforeExpiry: 60,
      windowDaysAfterExpiry: 60,
    ),
    const RenewalPlan(
      planId: 'planExt24WM',
      manufacturerId: 'mfgA',
      category: 'washing_machine',
      name: 'Aster Care +24 Months',
      addMonths: 24,
      pricePaise: 249900,
      windowDaysBeforeExpiry: 60,
      windowDaysAfterExpiry: 60,
    ),
    const RenewalPlan(
      planId: 'planExt12TV',
      manufacturerId: 'mfgL',
      category: 'television',
      name: 'Lumen Shield +12 Months',
      addMonths: 12,
      pricePaise: 199900,
      windowDaysBeforeExpiry: 60,
      windowDaysAfterExpiry: 60,
    ),
    const RenewalPlan(
      planId: 'planExt12LP',
      manufacturerId: 'mfgN',
      category: 'laptop',
      name: 'NovaCare +12 Months',
      addMonths: 12,
      pricePaise: 299900,
      windowDaysBeforeExpiry: 60,
      windowDaysAfterExpiry: 60,
    ),
  ];

  static final List<WarrantyRecord> warranties = [
    WarrantyRecord(
      id: 'wt-2026-0001',
      manufacturerId: 'mfgA',
      retailerId: 'retV',
      retailerName: 'Metro Electronics',
      brand: 'Aster',
      model: 'AW-7 Washing Machine',
      category: 'washing_machine',
      serialDisplay: 'AS-123456',
      customerPhoneMasked: '+91 ******0001',
      purchaseOn: '2026-11-01',
      warrantyMonths: 24,
      expiresOn: '2028-11-01',
      status: StoredWarrantyStatus.active,
      verificationLevel: VerificationLevel.brandVerified,
      policyId: 'polWM',
      qrToken: 'TT-QR-91A4F2',
      history: [
        WarrantyHistoryEvent(
          type: 'Issued',
          at: DateTime.utc(2026, 11, 1, 8, 30),
          detail: 'Issued by Metro Electronics (brand verified).',
        ),
      ],
    ),
    WarrantyRecord(
      id: 'wt-2026-0002',
      manufacturerId: 'mfgL',
      retailerId: 'retV',
      retailerName: 'Metro Electronics',
      brand: 'Lumen',
      model: 'L55 Ultra 4K TV',
      category: 'television',
      serialDisplay: 'LM-440218',
      customerPhoneMasked: '+91 ******0001',
      purchaseOn: '2026-01-05',
      warrantyMonths: 12,
      expiresOn: '2027-01-05',
      status: StoredWarrantyStatus.active,
      verificationLevel: VerificationLevel.retailerIssued,
      policyId: 'polTV',
      qrToken: 'TT-QR-55C8E1',
      history: [
        WarrantyHistoryEvent(
          type: 'Issued',
          at: DateTime.utc(2026, 1, 5, 11, 15),
          detail: 'Issued by Metro Electronics.',
        ),
      ],
    ),
    WarrantyRecord(
      id: 'wt-2025-0014',
      manufacturerId: 'mfgN',
      retailerId: 'retK',
      retailerName: 'Kiran Digital Hub',
      brand: 'NovaTech',
      model: 'NovaBook Air 14',
      category: 'laptop',
      serialDisplay: 'NT-AB1024',
      customerPhoneMasked: '+91 ******0001',
      purchaseOn: '2025-11-10',
      warrantyMonths: 12,
      expiresOn: '2026-11-10',
      status: StoredWarrantyStatus.expired,
      verificationLevel: VerificationLevel.brandVerified,
      policyId: 'polLP',
      qrToken: 'TT-QR-72D1B0',
      history: [
        WarrantyHistoryEvent(
          type: 'Issued',
          at: DateTime.utc(2025, 11, 10, 9, 45),
          detail: 'Issued by Kiran Digital Hub (brand verified).',
        ),
      ],
    ),
    WarrantyRecord(
      id: 'wt-2026-0038',
      manufacturerId: 'mfgV',
      retailerId: 'self',
      retailerName: 'Uploaded by you',
      brand: 'Volta',
      model: 'V-Chill 260L Fridge',
      category: 'refrigerator',
      serialDisplay: 'VT-881209',
      customerPhoneMasked: '+91 ******0001',
      purchaseOn: '2026-06-14',
      warrantyMonths: 24,
      expiresOn: '2028-06-14',
      status: StoredWarrantyStatus.active,
      verificationLevel: VerificationLevel.customerUploaded,
      policyId: 'polRF',
      qrToken: 'TT-QR-SELF-38',
      history: [
        WarrantyHistoryEvent(
          type: 'Uploaded',
          at: DateTime.utc(2026, 6, 15, 7, 10),
          detail: 'Added from paper invoice by customer.',
        ),
      ],
    ),
  ];

  static final List<AuthorisationRecord> authorisations = [
    const AuthorisationRecord(
      id: 'auth-01',
      manufacturerId: 'mfgA',
      manufacturerName: 'Aster',
      retailerId: 'retV',
      retailerName: 'Metro Electronics',
      categories: ['washing_machine'],
      status: AuthorisationStatus.approved,
      decidedOn: '2026-10-12',
    ),
    const AuthorisationRecord(
      id: 'auth-02',
      manufacturerId: 'mfgA',
      manufacturerName: 'Aster',
      retailerId: 'retK',
      retailerName: 'Kiran Digital Hub',
      categories: ['washing_machine', 'television'],
      status: AuthorisationStatus.requested,
      decidedOn: '2026-12-18',
    ),
    const AuthorisationRecord(
      id: 'auth-03',
      manufacturerId: 'mfgL',
      manufacturerName: 'Lumen',
      retailerId: 'retV',
      retailerName: 'Metro Electronics',
      categories: ['television'],
      status: AuthorisationStatus.approved,
      decidedOn: '2026-09-20',
    ),
  ];

  static final List<ClaimRecord> claims = [
    ClaimRecord(
      id: 'clm-2026-0101',
      warrantyId: 'wt-2026-0001',
      productLabel: 'Aster AW-7 Washing Machine',
      brand: 'Aster',
      description: 'Drum spin cycle stops after 10 minutes with no physical damage.',
      status: ClaimStatus.inReview,
      suggestedCategory: ClaimCategory.manufacturingDefect,
      needsHumanReview: false,
      createdAt: DateTime.utc(2026, 12, 16, 6, 20),
      explanation: ExplanationRecord(
        id: 'exp-0101',
        factsUsed: const [
          ExplanationFact(key: 'warranty_id', value: 'wt-2026-0001'),
          ExplanationFact(key: 'expires_on', value: '2028-11-01'),
          ExplanationFact(key: 'expiry_check', value: 'Inside active period'),
        ],
        clausesUsed: [policies.first.clauses[0], policies.first.clauses[5]],
        reasoningSteps: const [
          'Purchase date is 01 Nov 2026 with 24 months coverage.',
          'Warranty is active on 16 Dec 2026.',
          'Symptom matches clause 1.1 (drum assembly defect); routed for manufacturer review.',
        ],
        advisory: true,
        promptVersion: 'claim-draft.v1',
      ),
    ),
  ];

  static final List<WorkflowRun> workflowRuns = [
    WorkflowRun(
      id: 'run-1001',
      type: 'Warranty issuance',
      subjectLabel: 'Aster AW-7 • AS-123456',
      outcome: 'success',
      startedAt: DateTime.utc(2026, 11, 1, 8, 30),
      steps: [
        WorkflowStep(
          name: 'Retailer verified',
          status: WorkflowStepStatus.ok,
          detail: 'Metro Electronics is verified',
          at: DateTime.utc(2026, 11, 1, 8, 30, 1),
        ),
        WorkflowStep(
          name: 'Authorisation check',
          status: WorkflowStepStatus.ok,
          detail: 'Approved for washing_machine on 12 Oct 2026',
          at: DateTime.utc(2026, 11, 1, 8, 30, 2),
        ),
        WorkflowStep(
          name: 'Serial format & uniqueness',
          status: WorkflowStepStatus.ok,
          detail: 'AS-123456 matches ^AS-[0-9]{6}\$ and reserved',
          at: DateTime.utc(2026, 11, 1, 8, 30, 3),
        ),
        WorkflowStep(
          name: 'Expiry computed',
          status: WorkflowStepStatus.ok,
          detail: '24 months from 01 Nov 2026 is 01 Nov 2028',
          at: DateTime.utc(2026, 11, 1, 8, 30, 4),
        ),
        WorkflowStep(
          name: 'Verification level & notify',
          status: WorkflowStepStatus.ok,
          detail: 'brand_verified • linked to ${Formatters.maskPhone('+919000000001')}',
          at: DateTime.utc(2026, 11, 1, 8, 30, 5),
        ),
      ],
    ),
    WorkflowRun(
      id: 'run-1002',
      type: 'Warranty issuance',
      subjectLabel: 'Aster AW-7 • AS-123456',
      outcome: 'rejected',
      startedAt: DateTime.utc(2026, 12, 17, 12, 15),
      steps: [
        WorkflowStep(
          name: 'Retailer verified',
          status: WorkflowStepStatus.ok,
          detail: 'Metro Electronics is verified',
          at: DateTime.utc(2026, 12, 17, 12, 15, 1),
        ),
        WorkflowStep(
          name: 'Serial uniqueness',
          status: WorkflowStepStatus.failed,
          detail: 'SERIAL_ALREADY_REGISTERED for Aster',
          at: DateTime.utc(2026, 12, 17, 12, 15, 2),
        ),
      ],
    ),
  ];

  static final List<BusinessAccount> businesses = [
    const BusinessAccount(
      id: 'mfgA',
      kind: 'Manufacturer',
      name: 'Aster Home Appliances',
      city: 'Pune',
      contact: 'compliance@aster-demo.in',
      status: BusinessStatus.verified,
    ),
    const BusinessAccount(
      id: 'retV',
      kind: 'Retailer',
      name: 'Metro Electronics',
      city: 'Mumbai',
      contact: 'desk@metro-demo.in',
      status: BusinessStatus.verified,
    ),
    const BusinessAccount(
      id: 'mfgB',
      kind: 'Manufacturer',
      name: 'Breeze Cooling Pvt Ltd',
      city: 'Bengaluru',
      contact: 'ops@breeze-demo.in',
      status: BusinessStatus.pending,
    ),
    const BusinessAccount(
      id: 'retP',
      kind: 'Retailer',
      name: 'Sunrise Appliances',
      city: 'Thane',
      contact: 'owner@sunrise-demo.in',
      status: BusinessStatus.pending,
    ),
  ];

  static final List<FlagRecord> flags = [
    FlagRecord(
      id: 'flg-01',
      kind: 'duplicate_serial_attempt',
      retailerName: 'Metro Electronics',
      detail: 'Serial AS-123456 submitted twice for Aster AW-7.',
      at: DateTime.utc(2026, 12, 17, 12, 15),
    ),
    FlagRecord(
      id: 'flg-02',
      kind: 'repeated_failures',
      retailerName: 'Sunrise Appliances',
      detail: '3 issuance attempts blocked while account status is pending.',
      at: DateTime.utc(2026, 12, 18, 9, 40),
    ),
  ];

  static final List<AuditLogEntry> auditLogs = [
    AuditLogEntry(
      id: 'aud-901',
      actorRole: 'manufacturer',
      action: 'authorisation.approved',
      subjectId: 'auth-01',
      at: DateTime.utc(2026, 10, 12, 10, 5),
    ),
    AuditLogEntry(
      id: 'aud-902',
      actorRole: 'retailer',
      action: 'warranty.issued',
      subjectId: 'wt-2026-0001',
      at: DateTime.utc(2026, 11, 1, 8, 30),
    ),
    AuditLogEntry(
      id: 'aud-903',
      actorRole: 'customer',
      action: 'claim.submitted',
      subjectId: 'clm-2026-0101',
      at: DateTime.utc(2026, 12, 16, 6, 20),
    ),
  ];

  static final List<NotificationItem> notifications = [
    NotificationItem(
      id: 'not-01',
      title: 'TV warranty expiring soon',
      body: 'Your Lumen L55 Ultra 4K TV warranty expires on 05 Jan 2027.',
      at: DateTime.utc(2026, 12, 19, 3, 30),
    ),
    NotificationItem(
      id: 'not-02',
      title: 'Claim moved to in review',
      body: 'Aster is reviewing claim clm-2026-0101.',
      at: DateTime.utc(2026, 12, 16, 11, 0),
      isRead: true,
    ),
  ];

  static final Map<String, WarrantyPolicy> policiesById = {
    for (final p in policies) p.policyId: p,
  };

  /// O(1) lookup backed by [policiesById] instead of scanning [policies].
  static WarrantyPolicy? policyById(String policyId) => policiesById[policyId];
}
