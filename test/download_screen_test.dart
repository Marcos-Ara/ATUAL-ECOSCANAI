import 'package:ecoscan_mobile/screens/download_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('botão Baixar APK abre o link direto do GitHub Releases', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    MethodCall? launchCall;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'launch') launchCall = call;
          return true;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: DownloadScreen())),
    );
    expect(find.text('Baixar APK'), findsOneWidget);
    await tester.tap(find.text('Baixar APK'));
    await tester.pumpAndSettle();

    expect(launchCall, isNotNull);
    expect(
      (launchCall!.arguments as Map<Object?, Object?>)['url'],
      'https://github.com/Marcos-Ara/ATUAL-ECOSCANAI/releases/download/APK/app-release.apk',
    );
    expect(tester.takeException(), isNull);
  });
}
