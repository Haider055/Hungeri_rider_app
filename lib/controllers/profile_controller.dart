import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../models/earnings_model.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/push_service.dart';
import '../services/session_service.dart';
import '../utils/app_snackbar.dart';
import '../widgets/delete_account_sheet.dart';
import 'OrdersController.dart';

/// The person behind the account: /rider/auth/me and what hangs off it.
/// Licence, CNIC and vehicle are changed by staff once a rider is approved.
///
/// Each action returns null when it worked, or the message to show.
class ProfileController extends GetxController {
  final _api = ApiService.instance;
  final _session = SessionService.instance;

  final RxBool busy = false.obs;

  Rx<UserModel?> get user => _session.user;

  Future<String?> saveDetails({
    required String firstName,
    required String lastName,
    required String email,
    required String currentPassword,
  }) => _run(() async {
    final emailChanged = email != (user.value?.email ?? '');
    final res = await _api.put('/auth/me', {
      'first_name': firstName,
      'last_name': lastName.isEmpty ? null : lastName,
      // Sent only when changed: the server asks for the password with it.
      if (emailChanged) 'email': email.isEmpty ? null : email,
      if (emailChanged) 'current_password': currentPassword,
    });
    await _save(res);
  });

  Future<String?> changePassword({
    required String current,
    required String password,
    required String confirmation,
  }) => _run(() async {
    await _api.put('/auth/me/password', {
      'current_password': current,
      'password': password,
      'password_confirmation': confirmation,
    });
  });

  /// Null too when the rider closed the picker without choosing.
  Future<String?> changePhoto(ImageSource source) => _run(() async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (picked == null) return;
    await _save(await _api.upload('/auth/me/avatar', 'avatar', picked.path));
  });

  Future<String?> removePhoto() =>
      _run(() async => _save(await _api.delete('/auth/me/avatar')));

  Future<String?> signOutEverywhere() => _run(() async {
    // While the token still works, or this phone would keep getting pushes.
    await PushService.instance.unregisterDevice();
    await _api.post('/auth/logout-all', {});
    // This handset's token is gone too.
    await Get.find<OrdersController>().logout(remote: false);
  });

  /// Null when it could not be read. The server has the final say on deleting.
  Future<RiderDebts?> debts() async {
    try {
      final res = await _api.get('/earnings');
      final earnings = EarningsModel.fromJson(
        (res['data'] as Map).cast<String, dynamic>(),
      );
      return (
        cashInHand: earnings.cashInHand,
        earningsDue: earnings.earningsDue,
      );
    } on ApiException catch (e) {
      // Not approved yet, so they have never delivered anything.
      return e.statusCode == 403 ? (cashInHand: 0.0, earningsDue: 0.0) : null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> deleteAccount(String password) => _run(() async {
    await _api.delete('/auth/me', {'current_password': password});
    // The server dropped this handset and its token with the account.
    await Get.find<OrdersController>().logout(remote: false);
    AppSnack.success('Account deleted', 'Your rider account is gone.');
  });

  Future<void> _save(dynamic res) => _session.saveUser(
    UserModel.fromJson((res['data'] as Map).cast<String, dynamic>()),
  );

  Future<String?> _run(Future<void> Function() action) async {
    if (busy.value) return 'Please wait a moment.';
    busy.value = true;
    try {
      await action();
      return null;
    } on UnauthorizedException catch (e) {
      Get.find<OrdersController>().sessionEnded();
      return e.message;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Something went wrong. Please try again.';
    } finally {
      busy.value = false;
    }
  }
}
