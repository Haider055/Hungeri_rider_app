import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hungeri_rider_app/utils/app_theme.dart';
import 'package:hungeri_rider_app/widgets/delete_account_sheet.dart';

void main() {
  Future<List<String>> open(
    WidgetTester tester,
    RiderDebts? debts, {
    String? problem,
  }) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sent = <String>[];
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: DeleteAccountSheet(
              loadDebts: () async => debts,
              onDelete: (password) async {
                sent.add(password);
                return problem;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return sent;
  }

  testWidgets('a rider holding cash cannot delete', (tester) async {
    await open(tester, (cashInHand: 2480, earningsDue: 3000));
    expect(find.textContaining('You still hold Rs 2,480.0'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('needs the password, and shows why the server refused', (
    tester,
  ) async {
    final sent = await open(tester, (
      cashInHand: 0,
      earningsDue: 0,
    ), problem: 'The password is wrong.');
    expect(find.textContaining('owes you'), findsNothing);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);

    await tester.enterText(find.byType(TextField), 'kolachi-2026');
    await tester.pump();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(sent, ['kolachi-2026']);
    expect(find.text('The password is wrong.'), findsOneWidget);
  });

  testWidgets('warns about unpaid earnings but allows it', (tester) async {
    await open(tester, (cashInHand: 0, earningsDue: 900));
    expect(find.textContaining('still owes you Rs 900.0'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('a balance that did not load still warns', (tester) async {
    await open(tester, null);
    expect(find.textContaining('If Hungeri still owes you'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });
}
