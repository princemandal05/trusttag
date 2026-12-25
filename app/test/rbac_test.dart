import 'package:flutter_test/flutter_test.dart';
import 'package:trusttag_app/core/auth/rbac.dart';
import 'package:trusttag_app/core/router/app_router.dart';

void main() {
  group('roleHasPermission', () {
    test('denies everything when signed out', () {
      for (final permission in AppPermission.values) {
        expect(
          roleHasPermission(
            UserRole.signedOut,
            permission,
            isBusinessVerified: true,
          ),
          isFalse,
        );
      }
    });

    test('grants customer only wallet read and claim creation', () {
      expect(
        roleHasPermission(UserRole.customer, AppPermission.walletReadOwn),
        isTrue,
      );
      expect(
        roleHasPermission(UserRole.customer, AppPermission.claimCreate),
        isTrue,
      );
      expect(
        roleHasPermission(UserRole.customer, AppPermission.warrantyIssue),
        isFalse,
      );
      expect(
        roleHasPermission(UserRole.customer, AppPermission.businessVerify),
        isFalse,
      );
      expect(
        roleHasPermission(UserRole.customer, AppPermission.auditRead),
        isFalse,
      );
    });

    test('requires verified business flag for retailer and manufacturer', () {
      expect(
        roleHasPermission(UserRole.retailer, AppPermission.warrantyIssue),
        isFalse,
      );
      expect(
        roleHasPermission(
          UserRole.retailer,
          AppPermission.warrantyIssue,
          isBusinessVerified: true,
        ),
        isTrue,
      );
      expect(
        roleHasPermission(
          UserRole.retailer,
          AppPermission.catalogueManage,
          isBusinessVerified: true,
        ),
        isFalse,
      );

      expect(
        roleHasPermission(UserRole.manufacturer, AppPermission.catalogueManage),
        isFalse,
      );
      expect(
        roleHasPermission(
          UserRole.manufacturer,
          AppPermission.catalogueManage,
          isBusinessVerified: true,
        ),
        isTrue,
      );
      expect(
        roleHasPermission(
          UserRole.manufacturer,
          AppPermission.authorisationDecide,
          isBusinessVerified: true,
        ),
        isTrue,
      );
      expect(
        roleHasPermission(
          UserRole.manufacturer,
          AppPermission.claimUpdateStatus,
          isBusinessVerified: true,
        ),
        isTrue,
      );
    });

    test('grants admin governance permissions without business powers', () {
      expect(
        roleHasPermission(UserRole.admin, AppPermission.businessVerify),
        isTrue,
      );
      expect(
        roleHasPermission(UserRole.admin, AppPermission.auditRead),
        isTrue,
      );
      expect(
        roleHasPermission(UserRole.admin, AppPermission.flagsManage),
        isTrue,
      );
      expect(
        roleHasPermission(UserRole.admin, AppPermission.warrantyReadAll),
        isTrue,
      );
      expect(
        roleHasPermission(
          UserRole.admin,
          AppPermission.warrantyIssue,
          isBusinessVerified: true,
        ),
        isFalse,
      );
      expect(
        roleHasPermission(UserRole.admin, AppPermission.claimCreate),
        isFalse,
      );
    });
  });

  group('canAccessRoute', () {
    test('enforces strict role isolation on routes', () {
      expect(canAccessRoute(UserRole.signedOut, AppRoutes.customer), isFalse);
      expect(canAccessRoute(UserRole.signedOut, AppRoutes.signIn), isTrue);

      expect(canAccessRoute(UserRole.customer, AppRoutes.customer), isTrue);
      expect(canAccessRoute(UserRole.customer, AppRoutes.retailer), isFalse);
      expect(canAccessRoute(UserRole.customer, AppRoutes.admin), isFalse);

      expect(canAccessRoute(UserRole.retailer, AppRoutes.retailer), isTrue);
      expect(
        canAccessRoute(UserRole.retailer, AppRoutes.manufacturer),
        isFalse,
      );

      expect(
        canAccessRoute(UserRole.manufacturer, AppRoutes.manufacturer),
        isTrue,
      );
      expect(canAccessRoute(UserRole.manufacturer, AppRoutes.admin), isFalse);

      expect(canAccessRoute(UserRole.admin, AppRoutes.admin), isTrue);
      expect(canAccessRoute(UserRole.admin, AppRoutes.customer), isFalse);
    });
  });
}
