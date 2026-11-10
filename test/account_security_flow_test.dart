import 'dart:async';
import 'dart:convert';

import 'package:ecoscan_mobile/screens/account_settings_screen.dart';
import 'package:ecoscan_mobile/services/auth_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _userId = 'a6f71a4e-1fc3-4377-9ab6-f0f62671a32b';
const _email = 'marcos@example.com';

class _Fixture {
  _Fixture({
    required this.auth,
    required this.client,
    required this.mockClient,
    required this.reauthenticationRequests,
    required this.userUpdates,
  });

  final _TestAuthSession auth;
  final SupabaseClient client;
  final MockClient mockClient;
  final List<int> reauthenticationRequests;
  final List<int> userUpdates;

  Future<void> dispose() async {
    auth.dispose();
    client.dispose();
    mockClient.close();
  }
}

class _TestAuthSession extends AuthSession {
  _TestAuthSession({required super.client});

  Future<List<Factor>> Function()? factorLoader;

  @override
  Future<List<Factor>> listVerifiedTotpFactors() {
    final loader = factorLoader;
    return loader == null ? super.listVerifiedTotpFactors() : loader();
  }
}

Future<_Fixture> _fixture({
  Completer<http.Response>? pendingReauthentication,
}) async {
  final reauthenticationRequests = <int>[];
  final userUpdates = <int>[];
  final user = <String, dynamic>{
    'id': _userId,
    'aud': 'authenticated',
    'email': _email,
    'created_at': '2026-01-01T00:00:00.000Z',
    'app_metadata': <String, dynamic>{
      'provider': 'google',
      'providers': <String>['google'],
    },
    'user_metadata': <String, dynamic>{'full_name': 'Marcos'},
    'identities': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': _userId,
        'user_id': _userId,
        'identity_id': 'google-identity',
        'provider': 'google',
        'identity_data': <String, dynamic>{'email': _email},
      },
    ],
    'factors': <dynamic>[],
  };

  final mockClient = MockClient((request) async {
    if (request.url.path.endsWith('/reauthenticate')) {
      reauthenticationRequests.add(1);
      return pendingReauthentication?.future ??
          http.Response(
            '{}',
            200,
            headers: {'content-type': 'application/json'},
          );
    }
    if (request.url.path.endsWith('/perfis')) {
      return http.Response(
        '[]',
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (request.url.path.endsWith('/user') && request.method == 'PUT') {
      userUpdates.add(1);
      return http.Response(
        jsonEncode(user),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    return http.Response(
      '{}',
      200,
      headers: {'content-type': 'application/json'},
    );
  });
  final client = SupabaseClient(
    'https://example.supabase.co',
    'test-publishable-key',
    httpClient: mockClient,
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  final expiry = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
  final payload = base64Url
      .encode(utf8.encode(jsonEncode({'exp': expiry, 'aal': 'aal1'})))
      .replaceAll('=', '');
  await client.auth.recoverSession(
    jsonEncode({
      'access_token': 'e30.$payload.signature',
      'refresh_token': 'test-refresh-token',
      'expires_in': 3600,
      'token_type': 'bearer',
      'user': user,
    }),
  );
  final auth = _TestAuthSession(client: client)
    ..account = Account(
      uid: _userId,
      email: _email,
      name: 'Marcos',
      verified: true,
    );
  return _Fixture(
    auth: auth,
    client: client,
    mockClient: mockClient,
    reauthenticationRequests: reauthenticationRequests,
    userUpdates: userUpdates,
  );
}

Widget _directScreen(_Fixture fixture) =>
    ChangeNotifierProvider<AuthSession>.value(
      value: fixture.auth,
      child: const MaterialApp(home: PasswordSettingsScreen()),
    );

Widget _pushableScreen(_Fixture fixture) =>
    ChangeNotifierProvider<AuthSession>.value(
      value: fixture.auth,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const PasswordSettingsScreen(),
                ),
              ),
              child: const Text('Abrir senha'),
            ),
          ),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('código de segurança aceita apenas dígitos e até oito caracteres', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fixture = await _fixture();
    addTearDown(fixture.dispose);
    await tester.pumpWidget(_directScreen(fixture));
    await tester.pumpAndSettle();

    expect(find.text('Código recebido por e-mail'), findsNothing);
    expect(fixture.reauthenticationRequests, isEmpty);

    await tester.tap(find.text('Enviar código por e-mail'));
    await tester.pumpAndSettle();
    expect(fixture.reauthenticationRequests, hasLength(1));
    expect(find.text('Código recebido por e-mail'), findsOneWidget);

    await tester.ensureVisible(find.text('Confirmar e definir senha'));
    await tester.tap(find.text('Confirmar e definir senha'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining(
        'Peça e informe o código enviado ao seu e-mail antes de alterar a senha.',
      ),
      findsOneWidget,
    );
    expect(fixture.userUpdates, isEmpty);

    await tester.ensureVisible(find.byType(TextField).first);
    await tester.enterText(find.byType(TextField).first, 'a1b2c3d4e5');
    await tester.pump();
    final code = tester
        .widget<TextField>(find.byType(TextField).first)
        .controller!
        .text;
    expect(code, matches(RegExp(r'^\d{0,8}$')));
  });

  testWidgets('duplo toque não dispara duas reautenticações', (tester) async {
    final pending = Completer<http.Response>();
    final fixture = await _fixture(pendingReauthentication: pending);
    addTearDown(fixture.dispose);
    await tester.pumpWidget(_directScreen(fixture));
    await tester.pumpAndSettle();

    final sendButton = find.text('Enviar código por e-mail');
    await tester.tap(sendButton);
    await tester.tap(sendButton);
    await tester.pump();
    expect(fixture.reauthenticationRequests, hasLength(1));

    pending.complete(
      http.Response('{}', 200, headers: {'content-type': 'application/json'}),
    );
    await tester.pumpAndSettle();
    expect(find.text('Código recebido por e-mail'), findsOneWidget);
  });

  testWidgets('voltar durante o envio não atualiza tela desmontada', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    final fixture = await _fixture(pendingReauthentication: pending);
    addTearDown(fixture.dispose);
    await tester.pumpWidget(_pushableScreen(fixture));
    await tester.tap(find.text('Abrir senha'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Enviar código por e-mail'));
    await tester.pump();
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    pending.complete(
      http.Response('{}', 200, headers: {'content-type': 'application/json'}),
    );
    await tester.pumpAndSettle();

    expect(find.text('Abrir senha'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'configuração MFA oferece nova tentativa sem afirmar estado incerto',
    (tester) async {
      final fixture = await _fixture();
      addTearDown(fixture.dispose);
      var attempts = 0;
      fixture.auth.factorLoader = () async {
        attempts++;
        if (attempts == 1) throw Exception('offline');
        return <Factor>[];
      };

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthSession>.value(
          value: fixture.auth,
          child: const MaterialApp(home: TwoStepVerificationScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tentar carregar novamente'), findsOneWidget);
      expect(find.text('Ativar verificação em duas etapas'), findsNothing);
      await tester.tap(find.text('Tentar carregar novamente'));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.text('Tentar carregar novamente'), findsNothing);
      expect(find.text('Ativar verificação em duas etapas'), findsOneWidget);
    },
  );

  testWidgets('desafio MFA permite recarregar fator após falha de rede', (
    tester,
  ) async {
    final fixture = await _fixture();
    addTearDown(fixture.dispose);
    var attempts = 0;
    fixture.auth.factorLoader = () async {
      attempts++;
      if (attempts == 1) throw Exception('offline');
      return <Factor>[];
    };

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthSession>.value(
        value: fixture.auth,
        child: const MaterialApp(home: MfaChallengeScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tentar carregar novamente'), findsOneWidget);

    await tester.tap(find.text('Tentar carregar novamente'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('Tentar carregar novamente'), findsNothing);
    expect(find.textContaining('Não foi possível localizar'), findsOneWidget);
  });
}
