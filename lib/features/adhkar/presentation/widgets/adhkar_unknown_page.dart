import 'package:flutter/material.dart';

import '../../../../shared/widgets/app_page_chrome.dart';

class AdhkarUnknownPage extends StatelessWidget {
  const AdhkarUnknownPage({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    return AppPageScaffold(
      child: Column(
        children: [
          AppTopBar(title: 'الأذكار', onBack: onBack),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AppIconTile(
                      icon: Icons.menu_book_outlined,
                      size: 64,
                      radius: 20,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'هذا الورد غير متوفر',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: colors.heading,
                      ),
                    ),
                    const SizedBox(height: 22),
                    AppPrimaryButton(
                      label: 'العودة إلى الأذكار',
                      onPressed: onBack,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
