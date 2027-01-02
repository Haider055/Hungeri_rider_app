import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../controllers/earnings_controller.dart';
import '../models/earnings_model.dart';
import '../utils/app_colors.dart';
import '../utils/app_text_styles.dart';
import '../utils/money.dart';
import '../widgets/info_card.dart';

final _day = DateFormat('d MMM yyyy');

class EarningsScreen extends GetView<EarningsController> {
  const EarningsScreen({super.key});

  Future<void> _pickRange(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2026),
      lastDate: now,
      initialDateRange: controller.range.value,
    );
    if (picked != null) await controller.pickRange(picked);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Earnings and cash')),
    body: RefreshIndicator(
      onRefresh: controller.reload,
      child: Obx(() {
        final data = controller.earnings.value;
        final error = controller.error.value;
        final range = controller.range.value;
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(16.r),
          children: [
            if (error.isNotEmpty) ...[
              InfoCard(
                child: Text(
                  error,
                  style: AppText.small.copyWith(
                    color: const Color(MyColors.error),
                  ),
                ),
              ),
              SizedBox(height: 12.h),
            ],
            if (data == null && error.isEmpty)
              Padding(
                padding: EdgeInsets.only(top: 120.h),
                child: const Center(child: CircularProgressIndicator()),
              ),
            if (data != null) ...[
              _BalanceCard(data: data),
              SizedBox(height: 12.h),
              _PeriodCard(title: 'Today', period: data.today),
              SizedBox(height: 12.h),
              _PeriodCard(title: 'This week', period: data.thisWeek),
              SizedBox(height: 12.h),
              if (range != null) ...[
                _PeriodCard(
                  title:
                      '${_day.format(range.start)} to ${_day.format(range.end)}',
                  period: data.period,
                ),
                SizedBox(height: 4.h),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _pickRange(context),
                  icon: const Icon(Icons.date_range_rounded),
                  label: Text(range == null ? 'Choose dates' : 'Change dates'),
                ),
              ),
              SizedBox(height: 12.h),
              Text('Handovers and payouts', style: AppText.h3),
              SizedBox(height: 10.h),
              if (controller.settlements.isEmpty)
                Text(
                  'Cash you hand over and payouts you receive are listed here.',
                  style: AppText.small,
                ),
              for (final entry in controller.settlements) ...[
                _SettlementRow(entry: entry),
                SizedBox(height: 10.h),
              ],
              if (controller.page.value.hasMore)
                TextButton(
                  onPressed: controller.loadingMore.value
                      ? null
                      : controller.loadMore,
                  child: Text(
                    controller.loadingMore.value ? 'Loading…' : 'Show more',
                  ),
                ),
            ],
          ],
        );
      }),
    ),
  );
}

class _BalanceCard extends StatelessWidget {
  final EarningsModel data;
  const _BalanceCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final net = data.net;
    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            net > 0
                ? 'You owe Hungeri'
                : net < 0
                ? 'Hungeri owes you'
                : 'All settled',
            style: AppText.small,
          ),
          SizedBox(height: 4.h),
          Text(formatMoney(net.abs()), style: AppText.h1),
          SizedBox(height: 12.h),
          LabelledValue('Cash in hand', formatMoney(data.cashInHand)),
          SizedBox(height: 6.h),
          LabelledValue('Your unpaid earnings', formatMoney(data.earningsDue)),
        ],
      ),
    );
  }
}

class _PeriodCard extends StatelessWidget {
  final String title;
  final EarningsPeriod period;
  const _PeriodCard({required this.title, required this.period});

  @override
  Widget build(BuildContext context) => InfoCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppText.bodyMid),
        SizedBox(height: 8.h),
        LabelledValue('Earned', formatMoney(period.earned)),
        SizedBox(height: 6.h),
        LabelledValue('Deliveries', '${period.deliveries}'),
        SizedBox(height: 6.h),
        LabelledValue('Cash collected', formatMoney(period.cashCollected)),
      ],
    ),
  );
}

class _SettlementRow extends StatelessWidget {
  final SettlementModel entry;
  const _SettlementRow({required this.entry});

  @override
  Widget build(BuildContext context) => InfoCard(
    child: Row(
      children: [
        Icon(
          entry.isPayout ? Icons.south_west_rounded : Icons.north_east_rounded,
          size: 18.sp,
          color: const Color(MyColors.textMute),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(entry.label, style: AppText.body),
              Text(
                [
                  if (entry.createdAt != null) _day.format(entry.createdAt!),
                  if (entry.note?.isNotEmpty == true) entry.note!,
                ].join(' • '),
                style: AppText.caption,
              ),
            ],
          ),
        ),
        SizedBox(width: 8.w),
        Text(formatMoney(entry.amount), style: AppText.bodyMid),
      ],
    ),
  );
}
