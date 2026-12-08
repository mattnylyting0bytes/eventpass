import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/core/widgets/ambient_background.dart';
import 'package:eventpass/core/widgets/glass_card.dart';
import 'package:eventpass/core/widgets/state_views.dart';

void main() {
  testWidgets('GlassCard renders child and handles tap', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: Scaffold(
        body: GlassCard(
          highlighted: true,
          onTap: () => tapped = true,
          child: const Text('Card body'),
        ),
      ),
    ));
    expect(find.text('Card body'), findsOneWidget);
    await tester.tap(find.text('Card body'));
    expect(tapped, isTrue);
  });

  testWidgets('ErrorView shows message and triggers retryButton', (tester) async {
    var retried = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: Scaffold(
        body: ErrorView(
          message: 'Load failed.',
          onRetry: () => retried = true,
        ),
      ),
    ));
    expect(find.text('Load failed.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('retryButton')));
    expect(retried, isTrue);
  });

  testWidgets('AmbientBackground, EmptyView, StatusBanner, SectionHeader render',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const Scaffold(
        body: AmbientBackground(
          child: Column(
            children: [
              SectionHeader(title: 'Events'),
              StatusBanner(message: 'Cancelled', icon: Icons.info),
              EmptyView(message: 'Nothing here.'),
            ],
          ),
        ),
      ),
    ));
    expect(find.text('Events'), findsOneWidget);
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.text('Nothing here.'), findsOneWidget);
  });
}
