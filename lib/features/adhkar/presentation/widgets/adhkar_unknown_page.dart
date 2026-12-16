import 'package:flutter/material.dart';

import 'package:mujahid/shared/widgets/worship_background.dart';
import 'package:mujahid/shared/widgets/worship_buttons.dart';
import 'package:mujahid/shared/theme/worship_palette.dart';
import 'package:mujahid/shared/widgets/worship_top_bar.dart';

class AdhkarUnknownPage extends StatelessWidget {
  const AdhkarUnknownPage({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    return Scaffold(
      body: WorshipBackground(
        child: SafeArea(
          child: Column(
            children: [
              WorshipTopBar(title: 'الأذكار', onBack: onBack),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.menu_book_outlined,
                          size: 46,
                          color: palette.gold,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'هذا الورد غير متوفر',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: palette.heading,
                          ),
                        ),
                        const SizedBox(height: 22),
                        WorshipPrimaryButton(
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
        ),
      ),
    );
  }
}
