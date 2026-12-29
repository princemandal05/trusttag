import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';

/// Live snapshot counts fetched from online Firestore (`trusttag-app`) + API
/// server health probe. Falls back cleanly to `null` when offline or in tests.
class LiveBackendStatus {
  const LiveBackendStatus({
    required this.apiHealthy,
    required this.apiUrl,
    required this.firestoreConnected,
    this.region,
    this.auditLogCount,
    this.warrantyCount,
    this.productCount,
    this.error,
  });

  final bool apiHealthy;
  final String apiUrl;
  final bool firestoreConnected;
  final String? region;
  final int? auditLogCount;
  final int? warrantyCount;
  final int? productCount;
  final String? error;
}

final liveBackendStatusProvider =
    FutureProvider.autoDispose<LiveBackendStatus>((ref) async {
  final api = ref.watch(trustTagApiClientProvider);
  var apiHealthy = false;
  String? region;
  String? error;

  try {
    final health = await api.healthCheck();
    apiHealthy = health['status'] == 'ok';
    region = health['region'] as String?;
  } on Object catch (err) {
    error = err.toString();
  }

  var firestoreConnected = false;
  int? auditCount;
  int? warrantyCount;
  int? productCount;

  if (Firebase.apps.isNotEmpty) {
    final db = FirebaseFirestore.instance;
    try {
      final results = await Future.wait([
        db.collection('manufacturers').limit(1).get(),
      ]);
      firestoreConnected = results.isNotEmpty;
    } on Object {
      firestoreConnected = false;
    }

    // Best-effort role-scoped counts (rules deny unauthorized collections safely).
    try {
      auditCount = (await db.collection('auditLogs').limit(50).get()).size;
    } on Object {
      auditCount = null;
    }
    try {
      warrantyCount = (await db.collection('warranties').limit(50).get()).size;
    } on Object {
      warrantyCount = null;
    }
    try {
      productCount = (await db.collection('products').limit(50).get()).size;
    } on Object {
      productCount = null;
    }
  }

  return LiveBackendStatus(
    apiHealthy: apiHealthy,
    apiUrl: api.baseUrl,
    firestoreConnected: firestoreConnected,
    region: region,
    auditLogCount: auditCount,
    warrantyCount: warrantyCount,
    productCount: productCount,
    error: error,
  );
});
