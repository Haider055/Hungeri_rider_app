import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hungeri_rider_app/models/rider_model.dart';
import 'package:hungeri_rider_app/routes/app_pages.dart';
import 'package:hungeri_rider_app/screens/signup_screen.dart';
import 'package:hungeri_rider_app/utils/app_routes.dart';

void main() {
  testWidgets('a new rider gets from sign-in to the sign-up form', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => GetMaterialApp(
          initialRoute: AppRoutes.login,
          getPages: AppPages.pages,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Become a rider'));
    await tester.pumpAndSettle();
    expect(find.text('Create account'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), '0301 2345678');
    await tester.enterText(find.byType(TextField).at(1), 'lahore-ride-1');
    await tester.enterText(find.byType(TextField).at(2), 'lahore-ride-2');
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.text('The two passwords are not the same.'), findsOneWidget);
  });

  test('reads the signup state from GET /rider/me', () {
    final rider = RiderModel.fromJson({
      'id': '01K',
      'vehicle_type': 'motorbike',
      'vehicle_number': null,
      'cnic': null,
      'approval': {
        'status': 'rejected',
        'label': 'Documents not approved',
        'message': 'Your documents were not approved.',
        'can_work': false,
        'can_edit': true,
        'rejection_reason': 'The licence photo is blurry.',
        'missing': ['Your CNIC number'],
      },
      'documents': [
        {'id': '1', 'type': 'licence_front', 'file_name': 'licence.jpg'},
      ],
    });
    expect(rider.canEdit, isTrue);
    expect(rider.canWork, isFalse);
    expect(rider.rejectionReason, 'The licence photo is blurry.');
    expect(rider.missing, ['Your CNIC number']);
    expect(rider.document('licence_front')?.fileName, 'licence.jpg');
    expect(rider.document('licence_back'), isNull);
  });

  ({Map<String, dynamic>? details, String? problem}) form({
    String cnic = '35202-1234567-1',
    String vehicle = 'motorbike',
    String plate = 'KHI-4521',
  }) => readSignupForm(
    firstName: ' Bilal ',
    lastName: '',
    email: '',
    cnic: cnic,
    vehicleType: vehicle,
    vehicleNumber: plate,
  );

  test('sends the details the way the server takes them', () {
    expect(form().details, {
      'first_name': 'Bilal',
      'last_name': null,
      'email': null,
      'cnic': '3520212345671',
      'vehicle_type': 'motorbike',
      'vehicle_number': 'KHI-4521',
    });
  });

  test('a bicycle needs no number, anything else does', () {
    expect(form(plate: '').problem, contains('vehicle number'));
    expect(form(vehicle: 'bicycle', plate: '').problem, isNull);
  });

  test('a short CNIC is refused', () {
    expect(form(cnic: '35202').problem, contains('13 digits'));
  });
}
