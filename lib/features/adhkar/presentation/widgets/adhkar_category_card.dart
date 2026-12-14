import 'package:flutter/material.dart';

import '../../domain/entities/adhkar_category.dart';
import 'package:mujahid/shared/theme/worship_palette.dart';

IconData adhkarCategoryIcon(String categoryId) => switch (categoryId) {
  'morning' => Icons.wb_sunny_outlined,
  'evening' => Icons.wb_twilight_outlined,
  'after_prayer' => Icons.menu_book_outlined,
  _ => Icons.dark_mode_outlined,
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
    final palette = WorshipPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 15, 16, 15),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [
                        palette.iconBackground,
                        palette.goldSoft.withValues(alpha: 0.35),
                      ],
                    ),
                    border: Border.all(
                      color: palette.goldSoft.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Icon(
                    adhkarCategoryIcon(category.id),
                    color: palette.gold,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category.title,
                        textAlign: TextAlign.start,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 19,
                          height: 1.3,
                          fontWeight: FontWeight.w800,
                          color: palette.heading,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        category.subtitle,
                        textAlign: TextAlign.start,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.5,
                          height: 1.5,
                          color: palette.muted,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        category.detail,
                        textAlign: TextAlign.start,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5,
                          height: 1.5,
                          color: palette.gold.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_left_rounded,
                  size: 22,
                  textDirection: TextDirection.ltr,
                  color: palette.heading.withValues(alpha: 0.65),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
