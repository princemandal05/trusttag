import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:trusttag_app/data/firebase/api_client.dart';

void main() {
  test('attaches Bearer token and Idempotency-Key and unwraps result', () async {
    late http.Request captured;
    final client = TrustTagApiClient(
      baseUrl: 'http://127.0.0.1:8080/',
      getIdToken: () async => 'firebase-id-token-abc',
      httpClient: MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'result': {
              'warrantyId': 'wt-1',
              'expiresOn': '2028-12-29',
              'verificationLevel': 'brand_verified',
            },
          }),
          200,
        );
      }),
    );

    final res = await client.issueWarranty(
      customerPhone: '9000000001',
      productId: 'prod-washing_machine-1',
      serialNumber: 'AS-123456',
      purchaseOn: '2026-12-29',
      idempotencyKey: 'idem-key-12345',
    );

    expect(captured.url.toString(), 'http://127.0.0.1:8080/api/issueWarranty');
    expect(captured.headers['Authorization'], 'Bearer firebase-id-token-abc');
    expect(captured.headers['Idempotency-Key'], 'idem-key-12345');
    expect(res['warrantyId'], 'wt-1');
  });

  test('allows public verifyWarranty without token and maps HTTP errors cleanly', () async {
    final client = TrustTagApiClient(
      baseUrl: 'http://127.0.0.1:8080',
      getIdToken: () async => null,
      httpClient: MockClient((request) async {
        if (request.url.path == '/api/verifyWarranty') {
          expect(request.headers.containsKey('Authorization'), isFalse);
          return http.Response(
            jsonEncode({'result': {'brand': 'Aster', 'status': 'active'}}),
            200,
          );
        }
        return http.Response(
          jsonEncode({'code': 'resource-exhausted', 'message': 'Slow down'}),
          429,
        );
      }),
    );

    final verified = await client.verifyWarranty(
      warrantyId: 'wt-1',
      qrToken: 'tok_1234567890123456',
    );
    expect(verified['brand'], 'Aster');

    // Missing token on auth-required endpoint fails locally with 401.
    await expectLater(
      () => client.exportMyData(),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 401)
            .having((e) => e.code, 'code', 'unauthenticated'),
      ),
    );
  });

  test('throws ApiException on non-2xx server responses', () async {
    final client = TrustTagApiClient(
      baseUrl: 'http://127.0.0.1:8080',
      getIdToken: () async => 'tok',
      httpClient: MockClient(
        (_) async => http.Response(
          jsonEncode({'code': 'permission-denied', 'message': 'Denied'}),
          403,
        ),
      ),
    );

    await expectLater(
      () => client.deleteMyData(),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)
            .having((e) => e.code, 'code', 'permission-denied'),
      ),
    );
  });
}
