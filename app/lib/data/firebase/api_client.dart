import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/utils/api_timeout.dart';
import 'auth_service.dart';

/// Default local server URL (override on Android emulator with
/// `--dart-define=TRUSTTAG_API_URL=http://10.0.2.2:8080` or hosted HTTPS URL).
const String kDefaultTrustTagApiUrl = String.fromEnvironment(
  'TRUSTTAG_API_URL',
  defaultValue: 'http://127.0.0.1:8080',
);

class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    required this.statusCode,
  });

  final String code;
  final String message;
  final int statusCode;

  @override
  String toString() => 'ApiException($statusCode $code): $message';
}

/// Cross-platform HTTP client connecting Flutter (Android / Windows / Web) to
/// TrustTag's live Spark-compatible Node.js API server (`functions/src/server.ts`).
class TrustTagApiClient {
  TrustTagApiClient({
    String? baseUrl,
    http.Client? httpClient,
    required this._getIdToken,
  })  : _baseUrl = (baseUrl ?? kDefaultTrustTagApiUrl).replaceAll(RegExp(r'/$'), ''),
        _http = httpClient ?? http.Client();

  final String _baseUrl;
  final http.Client _http;
  final Future<String?> Function() _getIdToken;

  String get baseUrl => _baseUrl;

  Future<Map<String, dynamic>> healthCheck() async {
    final response = await runWithTimeout(
      () => _http.get(Uri.parse('$_baseUrl/healthz')),
      timeout: AppTimeouts.publicRead,
      operation: 'healthz',
    );
    return _decodeRaw(response);
  }

  Future<Map<String, dynamic>> call(
    String endpoint, {
    Map<String, dynamic> data = const {},
    bool requireAuth = true,
    String? idempotencyKey,
    Duration timeout = AppTimeouts.standardCall,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
        'Idempotency-Key': idempotencyKey.trim(),
    };

    if (requireAuth) {
      final token = await _getIdToken();
      if (token == null || token.isEmpty) {
        throw const ApiException(
          code: 'unauthenticated',
          message: 'Please sign in before calling this action.',
          statusCode: 401,
        );
      }
      headers['Authorization'] = 'Bearer $token';
    }

    final response = await runWithTimeout(
      () => _http.post(
        Uri.parse('$_baseUrl/api/$endpoint'),
        headers: headers,
        body: jsonEncode(data),
      ),
      timeout: timeout,
      operation: endpoint,
    );

    final decoded = _decodeRaw(response);
    final result = decoded['result'];
    if (result is Map<String, dynamic>) {
      return result;
    }
    return decoded;
  }

  Map<String, dynamic> _decodeRaw(http.Response response) {
    Map<String, dynamic> body;
    try {
      final parsed = jsonDecode(response.body);
      body = parsed is Map<String, dynamic>
          ? parsed
          : <String, dynamic>{'data': parsed};
    } on FormatException {
      body = <String, dynamic>{
        'code': 'invalid-response',
        'message': response.body,
      };
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    }

    throw ApiException(
      code: (body['code'] as String?) ?? 'http-error',
      message: (body['message'] as String?) ??
          (body['error'] as String?) ??
          'Request failed (${response.statusCode}).',
      statusCode: response.statusCode,
    );
  }

  // Phase 1 — Auth, roles, business verification
  Future<Map<String, dynamic>> registerBusiness({
    required String kind,
    required String name,
    required String contact,
    String? city,
  }) =>
      call('registerBusiness', data: {
        'kind': kind,
        'name': name,
        'contact': contact,
        if (city != null && city.isNotEmpty) 'city': city,
      });

  Future<Map<String, dynamic>> adminDecideBusiness({
    required String businessId,
    required String kind,
    required String decision,
    String? note,
  }) =>
      call('adminDecideBusiness', data: {
        'businessId': businessId,
        'kind': kind,
        'decision': decision,
        if (note != null && note.isNotEmpty) 'note': note,
      });

  Future<Map<String, dynamic>> linkPendingWarranties() =>
      call('linkPendingWarranties');

  // Phase 2 — Authorisation & catalogue
  Future<Map<String, dynamic>> inviteRetailer({
    required String retailerContact,
    List<String> categories = const [],
  }) =>
      call('inviteRetailer', data: {
        'retailerContact': retailerContact,
        'categories': categories,
      });

  Future<Map<String, dynamic>> requestAuthorisation({
    required String manufacturerId,
    List<String> categories = const [],
  }) =>
      call('requestAuthorisation', data: {
        'manufacturerId': manufacturerId,
        'categories': categories,
      });

  Future<Map<String, dynamic>> decideAuthorisation({
    required String authId,
    required String decision,
  }) =>
      call('decideAuthorisation', data: {
        'authId': authId,
        'decision': decision,
      });

  Future<Map<String, dynamic>> upsertProduct(Map<String, dynamic> payload) =>
      call('upsertProduct', data: payload);

  Future<Map<String, dynamic>> upsertPolicy(Map<String, dynamic> payload) =>
      call('upsertPolicy', data: payload);

  Future<Map<String, dynamic>> upsertPlan(Map<String, dynamic> payload) =>
      call('upsertPlan', data: payload);

  // Phase 3 — Live warranty issuance & verification
  Future<Map<String, dynamic>> issueWarranty({
    required String customerPhone,
    required String productId,
    required String serialNumber,
    required String purchaseOn,
    String? idempotencyKey,
  }) =>
      call(
        'issueWarranty',
        idempotencyKey: idempotencyKey,
        data: {
          'customerPhone': customerPhone,
          'productId': productId,
          'serialNumber': serialNumber,
          'purchaseOn': purchaseOn,
        },
      );

  Future<Map<String, dynamic>> addCustomerWarranty({
    required String brand,
    required String model,
    required String serialNumber,
    required String purchaseOn,
    required int warrantyMonths,
  }) =>
      call('addCustomerWarranty', data: {
        'brand': brand,
        'model': model,
        'serialNumber': serialNumber,
        'purchaseOn': purchaseOn,
        'warrantyMonths': warrantyMonths,
      });

  Future<Map<String, dynamic>> verifyWarranty({
    required String warrantyId,
    required String qrToken,
  }) =>
      call(
        'verifyWarranty',
        requireAuth: false,
        timeout: AppTimeouts.publicRead,
        data: {'warrantyId': warrantyId, 'qrToken': qrToken},
      );

  Future<Map<String, dynamic>> listAuthorisedProducts({String? manufacturerId}) =>
      call('listAuthorisedProducts', data: {
        'manufacturerId': ?manufacturerId,
      });

  Future<Map<String, dynamic>> getWarrantyTerms(String warrantyId) =>
      call('getWarrantyTerms', data: {'warrantyId': warrantyId});

  Future<Map<String, dynamic>> getUploadUrl({
    required String purpose,
    required String contentType,
    required int sizeBytes,
    String? warrantyId,
  }) =>
      call('getUploadUrl', data: {
        'purpose': purpose,
        'contentType': contentType,
        'sizeBytes': sizeBytes,
        'warrantyId': ?warrantyId,
      });

  Future<Map<String, dynamic>> getDocumentUrl({
    required String kind,
    String? warrantyId,
    String? renewalId,
  }) =>
      call('getDocumentUrl', data: {
        'kind': kind,
        'warrantyId': ?warrantyId,
        'renewalId': ?renewalId,
      });

  // Phase 5 — AI assistant
  Future<Map<String, dynamic>> askAssistant({
    required String warrantyId,
    required String question,
  }) =>
      call(
        'askAssistant',
        timeout: AppTimeouts.aiAssistant,
        data: {'warrantyId': warrantyId, 'question': question},
      );

  // Phase 6 — Claims & claim agent
  Future<Map<String, dynamic>> startClaimDraft({
    required String warrantyId,
    required String description,
    List<String> photoPaths = const [],
  }) =>
      call(
        'startClaimDraft',
        timeout: AppTimeouts.aiAssistant,
        data: {
          'warrantyId': warrantyId,
          'description': description,
          'photoPaths': photoPaths,
        },
      );

  Future<Map<String, dynamic>> submitClaim({
    required String draftId,
    required String confirmationToken,
  }) =>
      call('submitClaim', data: {
        'draftId': draftId,
        'confirmationToken': confirmationToken,
      });

  Future<Map<String, dynamic>> updateClaimStatus({
    required String claimId,
    required String status,
    String? note,
  }) =>
      call('updateClaimStatus', data: {
        'claimId': claimId,
        'status': status,
        if (note != null && note.isNotEmpty) 'note': note,
      });

  // Phase 7 — Renewals
  Future<Map<String, dynamic>> listEligiblePlans(String warrantyId) =>
      call('listEligiblePlans', data: {'warrantyId': warrantyId});

  Future<Map<String, dynamic>> purchaseRenewal({
    required String requestId,
    required String warrantyId,
    required String planId,
    required String testPaymentToken,
  }) =>
      call(
        'purchaseRenewal',
        idempotencyKey: requestId,
        data: {
          'requestId': requestId,
          'warrantyId': warrantyId,
          'planId': planId,
          'testPaymentToken': testPaymentToken,
        },
      );

  // Phase 8 — Privacy / DPDP
  Future<Map<String, dynamic>> exportMyData() => call('exportMyData');

  Future<Map<String, dynamic>> deleteMyData() =>
      call('deleteMyData', data: {'confirm': true});
}

final trustTagApiClientProvider = Provider<TrustTagApiClient>((ref) {
  final authService = ref.watch(trustTagAuthServiceProvider);
  return TrustTagApiClient(
    getIdToken: authService.getFreshIdToken,
  );
});
