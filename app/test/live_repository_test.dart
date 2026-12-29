import 'package:flutter_test/flutter_test.dart';
import 'package:trusttag_app/data/firebase/live_repository.dart';
import 'package:trusttag_app/data/models/trusttag_models.dart';

void main() {
  group('FirestoreMappers', () {
    test('maps warranty record honestly without fabricating brand_verified', () {
      final customerAdded = FirestoreMappers.warrantyFromMap('wt-1', {
        'brand': 'Aster',
        'model': 'AW-7',
        'category': 'washing_machine',
        'serialDisplay': 'AST-9012',
        'customerPhone': '+919000000123',
        'purchaseOn': '2026-12-01',
        'expiresOn': '2028-12-01',
        'status': 'active',
        'verificationLevel': 'customer_uploaded',
      });
      expect(customerAdded.verificationLevel, VerificationLevel.customerUploaded);
      expect(customerAdded.customerPhoneMasked, '+91 ******0123');
      expect(customerAdded.status, StoredWarrantyStatus.active);
    });

    test('maps void status and nested productSnapshot fields', () {
      final record = FirestoreMappers.warrantyFromMap('wt-2', {
        'manufacturerId': 'mfg-1',
        'retailerId': 'ret-1',
        'productSnapshot': {
          'brand': 'KovaiTech',
          'model': 'Phone Z',
          'category': 'mobile_phone',
        },
        'status': 'void',
        'verificationLevel': 'brand_verified',
        'history': [
          {
            'type': 'issued',
            'at': '2026-12-01T10:00:00Z',
            'note': 'Issued by authorised retailer',
          },
        ],
      });
      expect(record.brand, 'KovaiTech');
      expect(record.model, 'Phone Z');
      expect(record.status, StoredWarrantyStatus.voided);
      expect(record.verificationLevel, VerificationLevel.brandVerified);
      expect(record.history, hasLength(1));
    });

    test('maps business account, claim status, notification, and workflow run', () {
      final biz = FirestoreMappers.businessFromMap('ret-1', 'retailer', {
        'shopName': 'Metro Electronics',
        'city': 'Mumbai',
        'contact': 'desk@metro.in',
        'status': 'verified',
      });
      expect(biz.name, 'Metro Electronics');
      expect(biz.status, BusinessStatus.verified);

      expect(
        FirestoreMappers.parseClaimStatus('approved_by_manufacturer'),
        ClaimStatus.approvedByManufacturer,
      );
      expect(
        FirestoreMappers.parseClaimStatus('declined_by_manufacturer'),
        ClaimStatus.declinedByManufacturer,
      );

      final notif = FirestoreMappers.notificationFromMap('n-1', {
        'title': 'Warranty expires in 7 days',
        'body': 'Check eligible renewal plans.',
        'createdAt': '2026-12-20T09:00:00Z',
        'readAt': '2026-12-20T10:00:00Z',
      });
      expect(notif.isRead, isTrue);

      final run = FirestoreMappers.workflowRunFromMap('wf-1', {
        'type': 'issue_warranty',
        'subjectId': 'wt-2',
        'outcome': 'issued',
        'startedAt': '2026-12-20T09:00:00Z',
        'steps': [
          {
            'name': 'check_authorisation',
            'status': 'ok',
            'detail': 'Approved for mobile_phone',
            'at': '2026-12-20T09:00:01Z',
          },
          {
            'name': 'serial_registry',
            'status': 'failed',
            'detail': 'Duplicate detected',
            'at': '2026-12-20T09:00:02Z',
          },
        ],
      });
      expect(run.steps, hasLength(2));
      expect(run.steps[0].status, WorkflowStepStatus.ok);
      expect(run.steps[1].status, WorkflowStepStatus.failed);
    });
  });
}
