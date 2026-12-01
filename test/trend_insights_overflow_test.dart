import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:its19/screens/trend_insights_page.dart';
import 'package:its19/services/statistics_analytics_service.dart';
import 'package:its19/services/trending_insights_service.dart';
import 'package:its19/theme/app_theme.dart';

/// Dar telefon genişliği ve büyük sistem yazısı trend kartını taşırmaz.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('320 genişlikte ve 1.3 yazı ölçeğinde taşma yok', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const String hashtag =
        '#SokakLambasiGunlerdirYanmiyorVeKimseIlgilenmiyorBuCokUzunBirBaslik';
    const String title =
        'Sokak lambası günlerdir yanmıyor ve kimse ilgilenmiyor';
    const String category =
        'Komşuluk ve site yönetimi ile ilgili uzun kategori adı';

    final CaseInsight insight = CaseInsight(
      id: 'overflow-case',
      title: title,
      category: category,
      subCategory: null,
      hashtag: hashtag,
      supportCount: 1280,
      opposeCount: 640,
      commentCount: 320,
      openedAt: DateTime(2024, 6, 1),
      resultAt: null,
      createdAt: DateTime(2024, 6, 1),
      ownerEmail: 'ayse@example.com',
      source: CaseSource.opened,
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: WhoBoomTheme.light,
        builder: (BuildContext context, Widget? child) {
          final MediaQueryData media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: TrendInsightsPage(
          userEmail: 'ayse@example.com',
          insightsLoader: ({String? userEmail}) async {
            return TrendingInsights(
              trendDavalar: <CaseInsight>[insight],
              trendHaykirislar: const <CaseInsight>[],
              generatedAt: DateTime(2024, 6, 1),
            );
          },
        ),
      ),
    );

    await tester.pump();
    await tester.pump();

    expect(find.text(title), findsOneWidget);
    expect(find.text(hashtag), findsOneWidget);
    expect(find.text('#1'), findsOneWidget);
    expect(find.text(category), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
