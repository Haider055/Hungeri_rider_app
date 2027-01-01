import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../models/earnings_model.dart';
import '../services/api_service.dart';
import 'OrdersController.dart';

class EarningsController extends GetxController {
  final _api = ApiService.instance;

  final Rxn<EarningsModel> earnings = Rxn<EarningsModel>();
  final RxList<SettlementModel> settlements = <SettlementModel>[].obs;
  final Rxn<DateTimeRange> range = Rxn<DateTimeRange>();
  final RxString error = ''.obs;
  final RxBool loadingMore = false.obs;
  final Rx<PageInfo> page = const PageInfo().obs;

  @override
  void onInit() {
    super.onInit();
    reload();
  }

  Future<void> reload() async {
    error.value = '';
    await Future.wait([_loadEarnings(), _loadSettlements(1)]);
  }

  Future<void> pickRange(DateTimeRange? picked) async {
    range.value = picked;
    await _loadEarnings();
  }

  Future<void> _loadEarnings() async {
    final asked = range.value;
    final day = DateFormat('yyyy-MM-dd');
    final query = asked == null
        ? ''
        : '?from=${day.format(asked.start)}&to=${day.format(asked.end)}';
    try {
      final res = await _api.get('/earnings$query');
      // A slower answer for dates the rider has since changed.
      if (range.value != asked) return;
      earnings.value = EarningsModel.fromJson(
        (res['data'] as Map).cast<String, dynamic>(),
      );
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> loadMore() async {
    if (loadingMore.value || !page.value.hasMore) return;
    loadingMore.value = true;
    await _loadSettlements(page.value.page + 1);
    loadingMore.value = false;
  }

  Future<void> _loadSettlements(int number) async {
    try {
      final res = await _api.get('/settlements?page=$number');
      final list = (res['data'] as List).map(
        (e) => SettlementModel.fromJson((e as Map).cast<String, dynamic>()),
      );
      if (number == 1) {
        settlements.assignAll(list);
      } else {
        final known = settlements.map((s) => s.id).toSet();
        settlements.addAll(list.where((s) => !known.contains(s.id)));
      }
      page.value = PageInfo.fromJson(res['meta']);
    } catch (e) {
      _fail(e);
    }
  }

  void _fail(Object e) {
    if (e is UnauthorizedException) {
      Get.find<OrdersController>().sessionEnded();
      return;
    }
    error.value = e is ApiException ? e.message : 'Something went wrong.';
  }
}
