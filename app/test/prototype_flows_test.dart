import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trusttag_app/core/strings.dart';
import 'package:trusttag_app/core/theme/app_theme.dart';
import 'package:trusttag_app/core/utils/formatters.dart';
import 'package:trusttag_app/core/widgets/explanation_panel.dart';
import 'package:trusttag_app/core/widgets/warranty_card.dart';
import 'package:trusttag_app/core/widgets/workflow_timeline.dart';
import 'package:trusttag_app/data/mock/mock_dataset.dart';
import 'package:trusttag_app/data/mock/mock_state.dart';
import 'package:trusttag_app/data/models/trusttag_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Formatters', () {
    test('UT-APP-01 formats India date and paise money cleanly', () {
      expect(Formatters.formatIndiaDate('2027-11-01'), '01 Nov 2027');
      expect(Formatters.formatPaise(149900), '₹1,499');
      expect(Formatters.maskPhone('+919000000001'), '+91 ******0001');
      expect(Formatters.addMonthsClamped('2026-01-31', 1), '2026-02-28');
    });
  });

  group('MockAppNotifier workflows', () {
    test('issueWarranty rejects duplicate serial and unauthorised category', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(mockAppProvider.notifier);

      final dupRun = notifier.issueWarranty(
        customerPhone: '9000000001',
        product: MockDataset.products.first,
        rawSerial: 'AS-123456',
        purchaseOn: '2026-12-20',
      );
      expect(dupRun.outcome, 'rejected');
      expect(
        dupRun.steps.any((s) => s.status == WorkflowStepStatus.failed),
        isTrue,
      );

      final unauthRun = notifier.issueWarranty(
        customerPhone: '9000000001',
        product: MockDataset.products.last, // Volta refrigerator (not approved)
        rawSerial: 'VT-112233',
        purchaseOn: '2026-12-20',
      );
      expect(unauthRun.outcome, 'rejected');
    });

    test('askAssistant cites clause 2.1 for water damage and refuses unknown', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(mockAppProvider.notifier);
      final wm = MockDataset.warranties.first;

      notifier.askAssistant(warranty: wm, question: 'Is water damage covered?');
      final afterWater =
          container.read(mockAppProvider).messagesByWarranty[wm.id]!;
      expect(afterWater.last.clauseIds, contains('2.1'));
      expect(afterWater.last.refused, isFalse);

      notifier.askAssistant(
        warranty: wm,
        question: 'Is resale price guaranteed?',
      );
      final afterUnknown =
          container.read(mockAppProvider).messagesByWarranty[wm.id]!;
      expect(afterUnknown.last.refused, isTrue);
    });

    test('live local actions mutate products, plans, flags, notifications, and privacy',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(mockAppProvider.notifier);

      final initialProducts = container.read(mockAppProvider).products.length;
      notifier.addProduct(
        brand: 'Aster',
        model: 'SmartWash 8kg',
        category: 'washing_machine',
        defaultWarrantyMonths: 24,
        serialFormat: r'^[A-Z]{2}-\d{6}$',
        serialHint: 'AS-888888',
      );
      expect(
        container.read(mockAppProvider).products.length,
        initialProducts + 1,
      );

      final initialPlans = container.read(mockAppProvider).plans.length;
      notifier.addPlan(
        name: 'Aster Care+ 24m',
        category: 'washing_machine',
        addMonths: 24,
        pricePaise: 249900,
      );
      expect(container.read(mockAppProvider).plans.length, initialPlans + 1);

      final firstFlag = container.read(mockAppProvider).flags.first;
      notifier.resolveFlag(firstFlag.id);
      expect(
        container.read(mockAppProvider).flags.any((f) => f.id == firstFlag.id),
        isFalse,
      );

      notifier.markAllNotificationsRead();
      expect(
        container.read(mockAppProvider).notifications.every((n) => n.isRead),
        isTrue,
      );

      final wm = container.read(mockAppProvider).warranties.first;
      notifier.askAssistant(warranty: wm, question: 'Is water damage covered?');
      expect(
        container.read(mockAppProvider).messagesByWarranty[wm.id],
        isNotEmpty,
      );
      notifier.clearChat(wm.id);
      expect(
        container.read(mockAppProvider).messagesByWarranty.containsKey(wm.id),
        isFalse,
      );

      final exportJson = notifier.buildDataExportJson();
      expect(exportJson, contains('warranties'));
      expect(exportJson, contains('+91 ******0001'));

      notifier.addCustomerWarranty(
        brand: 'TestBrand',
        model: 'Unit',
        category: 'laptop',
        serialNumber: 'TB-111111',
        purchaseOn: '2026-12-01',
        warrantyMonths: 12,
      );
      notifier.deletePersonalData();
      expect(
        container.read(mockAppProvider).warranties.any(
              (w) => w.verificationLevel == VerificationLevel.customerUploaded,
            ),
        isFalse,
      );
      expect(container.read(mockAppProvider).notifications, isEmpty);
    });
  });

  group('Shared prototype widgets', () {
    testWidgets('UT-APP-04 WarrantyCard renders without overflow at 360dp',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: WarrantyCard(
                warranty: MockDataset.warranties.first,
                now: mockNowUtc,
                onTap: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.textContaining('AS-123456'), findsOneWidget);
      expect(find.text(AppStrings.verifyBrand), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('UT-APP-05 ExplanationPanel shows facts, clauses, and Advisory',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ExplanationPanel(
                explanation: MockDataset.claims.first.explanation,
              ),
            ),
          ),
        ),
      );

      expect(find.text(AppStrings.howDecidedTitle), findsOneWidget);
      expect(find.text(AppStrings.advisoryLabel), findsOneWidget);
      expect(find.text(AppStrings.advisoryDisclaimer), findsOneWidget);
    });

    testWidgets('WorkflowTimeline renders ok and failed steps', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: WorkflowTimeline(run: MockDataset.workflowRuns[1]),
            ),
          ),
        ),
      );

      expect(find.text('Serial uniqueness'), findsOneWidget);
      expect(find.text('SERIAL_ALREADY_REGISTERED for Aster'), findsOneWidget);
    });
  });
}
