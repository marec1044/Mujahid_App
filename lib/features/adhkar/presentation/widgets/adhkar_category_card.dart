import 'package:flutter/material.dart';

import '../../domain/entities/adhkar_category.dart';
import '../../../../shared/widgets/app_page_chrome.dart';

IconData adhkarCategoryIcon(String categoryId) => switch (categoryId) {
  'morning' => Icons.wb_sunny_outlined,
  'evening' => Icons.nights_stay_outlined,
  'sleep' => Icons.bedtime_outlined,
  'wake' => Icons.wb_twilight_outlined,
  'cleanliness' => Icons.wash_outlined,
  'prayer' => Icons.mosque_outlined,
  'after_prayer' => Icons.mosque_outlined,
  'hardship' => Icons.psychology_outlined,
  'death' => Icons.medical_services_outlined,
  'weather' => Icons.cloud_outlined,
  'food' => Icons.restaurant_outlined,
  'social' => Icons.group_outlined,
  'travel' => Icons.explore_outlined,
  'virtues' => Icons.stars_outlined,
  _ => Icons.menu_book_outlined,
};

class AdhkarCategoryCard extends StatelessWidget {
  const AdhkarCategoryCard({
    super.key,
    required this.category,
    required this.onTap,
  });

  final AdhkarCategory category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      child: Row(
        children: [
          AppIconTile(icon: adhkarCategoryIcon(category.id)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category.title,
                  textAlign: TextAlign.start,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 17,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: colors.heading,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  category.subtitle,
                  textAlign: TextAlign.start,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12.5,
                    height: 1.5,
                    color: colors.muted,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: colors.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        category.detail,
                        textAlign: TextAlign.start,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: colors.accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.chevron_left_rounded,
            size: 22,
            textDirection: TextDirection.ltr,
            color: colors.muted,
          ),
        ],
      ),
    );
  }
}
