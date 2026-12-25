import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trusttag_app/core/utils/optimistic_action.dart';
import 'package:trusttag_app/data/mock/mock_state.dart';
import 'package:trusttag_app/data/models/trusttag_models.dart';

void main() {
  group('runOptimistic', () {
    test('applies change immediately and keeps it on commit success', () async {
      var value = 'before';
      final completer = Completer<void>();

      final future = runOptimistic<String>(
        previous: value,
        apply: () => value = 'after',
        commit: () => completer.future,
        rollback: (prev) => value = prev,
      );

      // Optimistic value is visible immediately before async commit finishes.
      expect(value, 'after');

      completer.complete();
      final ok = await future;
      expect(ok, isTrue);
      expect(value, 'after');
    });

    test('rolls back to previous snapshot and calls onError when commit fails',
        () async {
      var value = 'before';
      Object? caught;

      final ok = await runOptimistic<String>(
        previous: value,
        apply: () => value = 'after',
        commit: () async => throw StateError('network-error'),
        rollback: (prev) => value = prev,
        onError: (err) => caught = err,
      );

      expect(ok, isFalse);
      expect(value, 'before');
      expect(caught, isA<StateError>());
    });
  });

  group('MockAppNotifier optimistic actions', () {
    test('rolls back resolved flag and claim status on remote failure',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(mockAppProvider.notifier);

      final initialFlags = container.read(mockAppProvider).flags;
      final flagId = initialFlags.first.id;
      final completer = Completer<void>();

      final flagFuture = notifier.resolveFlagOptimistic(
        flagId,
        remoteCommit: () => completer.future,
      );
      // Flag disappears immediately before remote resolves.
      expect(
        container.read(mockAppProvider).flags.any((f) => f.id == flagId),
        isFalse,
      );
      completer.completeError(Exception('server-down'));
      final flagOk = await flagFuture;
      expect(flagOk, isFalse);
      // Rolled back cleanly.
      expect(
        container.read(mockAppProvider).flags.any((f) => f.id == flagId),
        isTrue,
      );

      final claim = container.read(mockAppProvider).claims.first;
      final claimOk = await notifier.updateClaimStatusOptimistic(
        claim.id,
        ClaimStatus.approvedByManufacturer,
        remoteCommit: () async => throw Exception('permission-denied'),
      );
      expect(claimOk, isFalse);
      expect(
        container.read(mockAppProvider).claims.first.status,
        claim.status,
      );
    });
  });
}
