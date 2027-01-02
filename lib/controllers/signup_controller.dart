import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../models/rider_model.dart';
import '../services/api_service.dart';
import 'OrdersController.dart';

enum DocumentSource { camera, gallery, pdf }

/// Signup before approval: details, three documents, then send for review.
/// Each action returns null when it worked, or the message to show.
class SignupController extends GetxController {
  /// The server's limit for one file.
  static const maxBytes = 2 * 1024 * 1024;

  final _api = ApiService.instance;
  final _orders = Get.find<OrdersController>();

  final RxBool saving = false.obs;

  /// The document type being uploaded, or empty.
  final RxString uploading = ''.obs;

  Rxn<RiderModel> get rider => _orders.rider;

  Future<String?> saveDetails(Map<String, dynamic> details) =>
      _run(() => _save(details));

  /// Saves what is on the form and sends the signup to Hungeri.
  Future<String?> submit(Map<String, dynamic> details) => _run(() async {
    await _save(details);
    final res = await _api.post('/submit', {});
    _orders.applyRider(res['data']);
  });

  Future<void> _save(Map<String, dynamic> details) async {
    final res = await _api.put('/profile', details);
    _orders.applyRider(res['data']);
  }

  /// Null too when the rider closed the picker without choosing.
  Future<String?> upload(String type, DocumentSource source) async {
    if (uploading.value.isNotEmpty) return 'Wait for the other file to finish.';
    final path = await _pick(source);
    if (path == null) return null;
    if (await File(path).length() > maxBytes) {
      return 'That file is larger than 2 MB. Choose a smaller one.';
    }
    uploading.value = type;
    try {
      return await _run(() async {
        final res = await _api.upload(
          '/documents',
          'file',
          path,
          fields: {'type': type},
        );
        _orders.applyRider(res['data']);
      });
    } finally {
      uploading.value = '';
    }
  }

  Future<String?> _pick(DocumentSource source) async {
    if (source == DocumentSource.pdf) {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      return picked?.files.single.path;
    }
    // Large enough to read a licence, small enough for the 2 MB limit.
    final picked = await ImagePicker().pickImage(
      source: source == DocumentSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      maxWidth: 2000,
      maxHeight: 2000,
      imageQuality: 80,
    );
    return picked?.path;
  }

  Future<String?> _run(Future<void> Function() action) async {
    if (saving.value) return 'Please wait a moment.';
    saving.value = true;
    try {
      await action();
      return null;
    } on UnauthorizedException catch (e) {
      _orders.sessionEnded();
      return e.message;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Something went wrong. Please try again.';
    } finally {
      saving.value = false;
    }
  }
}
