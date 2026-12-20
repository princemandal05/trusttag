import 'package:flutter/foundation.dart';

enum VerificationLevel {
  brandVerified,
  retailerIssued,
  customerUploaded,
}

enum StoredWarrantyStatus {
  active,
  expired,
  voided,
}

enum ClaimStatus {
  submitted,
  inReview,
  moreInfoNeeded,
  approvedByManufacturer,
  declinedByManufacturer,
  closed,
}

enum ClaimCategory {
  manufacturingDefect,
  accidentalDamage,
  installationIssue,
  wearAndTear,
  outOfScope,
}

enum BusinessStatus {
  pending,
  verified,
  rejected,
  suspended,
}

enum AuthorisationStatus {
  invited,
  requested,
  approved,
  rejected,
  revoked,
}

enum WorkflowStepStatus {
  ok,
  failed,
  skipped,
}

@immutable
class PolicyClause {
  const PolicyClause({
    required this.id,
    required this.heading,
    required this.text,
    this.isExclusion = false,
  });

  final String id;
  final String heading;
  final String text;
  final bool isExclusion;
}

@immutable
class WarrantyPolicy {
  const WarrantyPolicy({
    required this.policyId,
    required this.manufacturerId,
    required this.category,
    required this.version,
    required this.title,
    required this.clauses,
    required this.claimProcedure,
  });

  final String policyId;
  final String manufacturerId;
  final String category;
  final int version;
  final String title;
  final List<PolicyClause> clauses;
  final String claimProcedure;
}

@immutable
class RenewalPlan {
  const RenewalPlan({
    required this.planId,
    required this.manufacturerId,
    required this.category,
    required this.name,
    required this.addMonths,
    required this.pricePaise,
    required this.windowDaysBeforeExpiry,
    required this.windowDaysAfterExpiry,
  });

  final String planId;
  final String manufacturerId;
  final String category;
  final String name;
  final int addMonths;
  final int pricePaise;
  final int windowDaysBeforeExpiry;
  final int windowDaysAfterExpiry;
}

@immutable
class WarrantyHistoryEvent {
  const WarrantyHistoryEvent({
    required this.type,
    required this.at,
    required this.detail,
  });

  final String type;
  final DateTime at;
  final String detail;
}

@immutable
class WarrantyRecord {
  const WarrantyRecord({
    required this.id,
    required this.manufacturerId,
    required this.retailerId,
    required this.retailerName,
    required this.brand,
    required this.model,
    required this.category,
    required this.serialDisplay,
    required this.customerPhoneMasked,
    required this.purchaseOn,
    required this.warrantyMonths,
    required this.expiresOn,
    required this.status,
    required this.verificationLevel,
    required this.policyId,
    required this.qrToken,
    required this.history,
  });

  final String id;
  final String manufacturerId;
  final String retailerId;
  final String retailerName;
  final String brand;
  final String model;
  final String category;
  final String serialDisplay;
  final String customerPhoneMasked;
  final String purchaseOn;
  final int warrantyMonths;
  final String expiresOn;
  final StoredWarrantyStatus status;
  final VerificationLevel verificationLevel;
  final String policyId;
  final String qrToken;
  final List<WarrantyHistoryEvent> history;

  WarrantyRecord copyWith({
    String? expiresOn,
    StoredWarrantyStatus? status,
    int? warrantyMonths,
    List<WarrantyHistoryEvent>? history,
  }) {
    return WarrantyRecord(
      id: id,
      manufacturerId: manufacturerId,
      retailerId: retailerId,
      retailerName: retailerName,
      brand: brand,
      model: model,
      category: category,
      serialDisplay: serialDisplay,
      customerPhoneMasked: customerPhoneMasked,
      purchaseOn: purchaseOn,
      warrantyMonths: warrantyMonths ?? this.warrantyMonths,
      expiresOn: expiresOn ?? this.expiresOn,
      status: status ?? this.status,
      verificationLevel: verificationLevel,
      policyId: policyId,
      qrToken: qrToken,
      history: history ?? this.history,
    );
  }
}

@immutable
class ProductRecord {
  const ProductRecord({
    required this.productId,
    required this.manufacturerId,
    required this.brand,
    required this.model,
    required this.category,
    required this.defaultWarrantyMonths,
    required this.serialFormat,
    required this.serialHint,
    required this.policyId,
  });

  final String productId;
  final String manufacturerId;
  final String brand;
  final String model;
  final String category;
  final int defaultWarrantyMonths;
  final String serialFormat;
  final String serialHint;
  final String policyId;
}

@immutable
class AuthorisationRecord {
  const AuthorisationRecord({
    required this.id,
    required this.manufacturerId,
    required this.manufacturerName,
    required this.retailerId,
    required this.retailerName,
    required this.categories,
    required this.status,
    required this.decidedOn,
  });

  final String id;
  final String manufacturerId;
  final String manufacturerName;
  final String retailerId;
  final String retailerName;
  final List<String> categories;
  final AuthorisationStatus status;
  final String decidedOn;

  AuthorisationRecord copyWith({
    AuthorisationStatus? status,
    String? decidedOn,
  }) {
    return AuthorisationRecord(
      id: id,
      manufacturerId: manufacturerId,
      manufacturerName: manufacturerName,
      retailerId: retailerId,
      retailerName: retailerName,
      categories: categories,
      status: status ?? this.status,
      decidedOn: decidedOn ?? this.decidedOn,
    );
  }
}

@immutable
class ExplanationFact {
  const ExplanationFact({required this.key, required this.value});
  final String key;
  final String value;
}

@immutable
class ExplanationRecord {
  const ExplanationRecord({
    required this.id,
    required this.factsUsed,
    required this.clausesUsed,
    required this.reasoningSteps,
    required this.advisory,
    required this.promptVersion,
  });

  final String id;
  final List<ExplanationFact> factsUsed;
  final List<PolicyClause> clausesUsed;
  final List<String> reasoningSteps;
  final bool advisory;
  final String promptVersion;
}

@immutable
class ClaimRecord {
  const ClaimRecord({
    required this.id,
    required this.warrantyId,
    required this.productLabel,
    required this.brand,
    required this.description,
    required this.status,
    required this.suggestedCategory,
    required this.needsHumanReview,
    required this.createdAt,
    required this.explanation,
  });

  final String id;
  final String warrantyId;
  final String productLabel;
  final String brand;
  final String description;
  final ClaimStatus status;
  final ClaimCategory suggestedCategory;
  final bool needsHumanReview;
  final DateTime createdAt;
  final ExplanationRecord explanation;

  ClaimRecord copyWith({ClaimStatus? status}) {
    return ClaimRecord(
      id: id,
      warrantyId: warrantyId,
      productLabel: productLabel,
      brand: brand,
      description: description,
      status: status ?? this.status,
      suggestedCategory: suggestedCategory,
      needsHumanReview: needsHumanReview,
      createdAt: createdAt,
      explanation: explanation,
    );
  }
}

@immutable
class WorkflowStep {
  const WorkflowStep({
    required this.name,
    required this.status,
    required this.detail,
    required this.at,
  });

  final String name;
  final WorkflowStepStatus status;
  final String detail;
  final DateTime at;
}

@immutable
class WorkflowRun {
  const WorkflowRun({
    required this.id,
    required this.type,
    required this.subjectLabel,
    required this.outcome,
    required this.startedAt,
    required this.steps,
  });

  final String id;
  final String type;
  final String subjectLabel;
  final String outcome;
  final DateTime startedAt;
  final List<WorkflowStep> steps;
}

@immutable
class BusinessAccount {
  const BusinessAccount({
    required this.id,
    required this.kind,
    required this.name,
    required this.city,
    required this.contact,
    required this.status,
  });

  final String id;
  final String kind;
  final String name;
  final String city;
  final String contact;
  final BusinessStatus status;

  BusinessAccount copyWith({BusinessStatus? status}) {
    return BusinessAccount(
      id: id,
      kind: kind,
      name: name,
      city: city,
      contact: contact,
      status: status ?? this.status,
    );
  }
}

@immutable
class FlagRecord {
  const FlagRecord({
    required this.id,
    required this.kind,
    required this.retailerName,
    required this.detail,
    required this.at,
  });

  final String id;
  final String kind;
  final String retailerName;
  final String detail;
  final DateTime at;
}

@immutable
class AuditLogEntry {
  const AuditLogEntry({
    required this.id,
    required this.actorRole,
    required this.action,
    required this.subjectId,
    required this.at,
  });

  final String id;
  final String actorRole;
  final String action;
  final String subjectId;
  final DateTime at;
}

@immutable
class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.at,
    this.isRead = false,
  });

  final String id;
  final String title;
  final String body;
  final DateTime at;
  final bool isRead;

  NotificationItem copyWith({bool? isRead}) {
    return NotificationItem(
      id: id,
      title: title,
      body: body,
      at: at,
      isRead: isRead ?? this.isRead,
    );
  }
}

@immutable
class AssistantMessage {
  const AssistantMessage({
    required this.id,
    required this.isUser,
    required this.text,
    this.refused = false,
    this.clauseIds = const [],
    this.explanation,
  });

  final String id;
  final bool isUser;
  final String text;
  final bool refused;
  final List<String> clauseIds;
  final ExplanationRecord? explanation;
}
