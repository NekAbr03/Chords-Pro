import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chordspro/widgets/pill_navigation_bar.dart';

void main() {
  testWidgets('selected destination shows its label and tapping switches', (
    tester,
  ) async {
    int selected = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            return Scaffold(
              bottomNavigationBar: PillNavigationBar(
                selectedIndex: selected,
                onTap: (index) => setState(() => selected = index),
                items: const [
                  PillNavItem(
                    icon: Icons.home_outlined,
                    selectedIcon: Icons.home,
                    label: 'Главная',
                  ),
                  PillNavItem(
                    icon: Icons.search,
                    selectedIcon: Icons.search,
                    label: 'Поиск',
                  ),
                  PillNavItem(
                    icon: Icons.favorite_border,
                    selectedIcon: Icons.favorite,
                    label: 'Сохраненные',
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );

    expect(find.text('Главная'), findsOneWidget);
    expect(find.text('Поиск'), findsNothing);

    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();

    expect(find.text('Поиск'), findsOneWidget);
    expect(find.text('Главная'), findsNothing);
    expect(find.text('Сохраненные'), findsNothing);
  });

  testWidgets('pill fits a narrow screen at large text scale', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: Scaffold(
            bottomNavigationBar: PillNavigationBar(
              selectedIndex: 2,
              onTap: (_) {},
              items: const [
                PillNavItem(
                  icon: Icons.home_outlined,
                  selectedIcon: Icons.home,
                  label: 'Главная',
                ),
                PillNavItem(
                  icon: Icons.search,
                  selectedIcon: Icons.search,
                  label: 'Поиск',
                ),
                PillNavItem(
                  icon: Icons.favorite_border,
                  selectedIcon: Icons.favorite,
                  label: 'Сохраненные',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
