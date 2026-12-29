import 'package:flutter_test/flutter_test.dart';
import 'package:trusttag_app/core/router/app_router.dart';
import 'package:trusttag_app/data/firebase/auth_service.dart';

void main() {
  test('parseRoleClaim maps exact valid roles and rejects unknown values', () {
    expect(parseRoleClaim('customer'), UserRole.customer);
    expect(parseRoleClaim('retailer'), UserRole.retailer);
    expect(parseRoleClaim('manufacturer'), UserRole.manufacturer);
    expect(parseRoleClaim('admin'), UserRole.admin);

    expect(parseRoleClaim(null), isNull);
    expect(parseRoleClaim('superadmin'), isNull);
    expect(parseRoleClaim('ADMIN'), isNull);
    expect(parseRoleClaim(123), isNull);
  });
}
