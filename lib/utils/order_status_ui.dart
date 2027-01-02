import 'package:flutter/material.dart';
import '../models/order_model.dart';
import 'app_colors.dart';

/// Short label, banner text, colour and icon for a delivery's current state.
({String chip, String banner, Color color, IconData icon}) orderStatusUi(
  OrderModel o,
) {
  if (o.deliveryFailed) {
    return (
      chip: 'Not delivered',
      banner: 'Could not be delivered',
      color: const Color(MyColors.rejected),
      icon: Icons.report_problem_outlined,
    );
  }
  if (o.status == OrderStatus.rejected) {
    return (
      chip: 'Rejected',
      banner: 'The restaurant turned it down — do not pick it up',
      color: const Color(MyColors.rejected),
      icon: Icons.cancel_outlined,
    );
  }
  if (o.status == OrderStatus.cancelled) {
    return (
      chip: 'Cancelled',
      banner: 'Cancelled — do not pick it up',
      color: const Color(MyColors.rejected),
      icon: Icons.cancel_outlined,
    );
  }
  if (o.status == OrderStatus.delivered) {
    return (
      chip: 'Delivered',
      banner: 'Delivered',
      color: const Color(MyColors.delivered),
      icon: Icons.task_alt_rounded,
    );
  }
  if (o.status == OrderStatus.pickedUp) {
    return (
      chip: 'Picked up',
      banner: 'On the way to the customer',
      color: const Color(MyColors.pickedUp),
      icon: Icons.two_wheeler_rounded,
    );
  }
  if (o.awaitingResponse) {
    return (
      chip: 'New',
      banner: 'New delivery — accept or hand back',
      color: const Color(MyColors.incoming),
      icon: Icons.notifications_active_outlined,
    );
  }
  if (o.status == OrderStatus.pending) {
    return (
      chip: 'Not confirmed',
      banner: 'Waiting for the restaurant to accept',
      color: const Color(MyColors.warning),
      icon: Icons.hourglass_top_rounded,
    );
  }
  if (o.status == OrderStatus.ready) {
    return (
      chip: 'Ready',
      banner: 'Ready at the counter — go pick it up',
      color: const Color(MyColors.success),
      icon: Icons.shopping_bag_outlined,
    );
  }
  return (
    chip: 'Preparing',
    banner: 'Restaurant is preparing — head over',
    color: const Color(MyColors.accepted),
    icon: Icons.storefront_rounded,
  );
}
