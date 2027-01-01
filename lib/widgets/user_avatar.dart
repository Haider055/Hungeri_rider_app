import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../utils/app_colors.dart';

/// The rider's photo, or their initial without one.
class UserAvatar extends StatelessWidget {
  final String name;
  final String? url;
  final double size;
  final Color background;
  const UserAvatar({
    super.key,
    required this.name,
    required this.size,
    this.url,
    this.background = const Color(MyColors.primaryLight),
  });

  @override
  Widget build(BuildContext context) {
    final initial = Center(
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: TextStyle(
          fontSize: size * 0.42,
          fontWeight: FontWeight.w700,
          color: const Color(MyColors.onPrimary),
        ),
      ),
    );
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: url == null || url!.isEmpty
          ? initial
          : CachedNetworkImage(
              imageUrl: url!,
              fit: BoxFit.cover,
              placeholder: (_, _) => initial,
              errorWidget: (_, _, _) => initial,
            ),
    );
  }
}
