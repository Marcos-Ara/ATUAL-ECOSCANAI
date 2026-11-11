import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/auth_session.dart';
import '../widgets/legal_acceptance_checkboxes.dart';

class LegalAcceptanceScreen extends StatefulWidget {
  const LegalAcceptanceScreen({super.key});

  @override
  State<LegalAcceptanceScreen> createState() => _LegalAcceptanceScreenState();
}

class _LegalAcceptanceScreenState extends State<LegalAcceptanceScreen> {
  bool _termsAccepted = false;
  bool _privacyAcknowledged = false;
  bool _busy = false;
  String? _message;

  Future<void> _accept() async {
    if (_busy || !_termsAccepted || !_privacyAcknowledged) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final synced = await context.read<AuthSession>().acceptLegalDocuments();
      if (mounted && !synced) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Confirmação salva neste dispositivo. Será sincronizada quando a internet voltar.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = error is AuthFailure
              ? error.toString()
              : 'Não foi possível salvar sua confirmação neste dispositivo. Tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Documentos atualizados')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Leia e confirme para continuar',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 10),
          const Text(
            'Os documentos do EcoScan AI foram atualizados. Seu aceite dos '
            'Termos e a confirmação de leitura da Política de Privacidade '
            'serão registrados na sua conta. Sem internet, a confirmação fica '
            'salva neste dispositivo e sincroniza quando a conexão voltar. '
            'Isso não substitui o consentimento separado para enviar amostras '
            'de treinamento.',
          ),
          const SizedBox(height: 14),
          LegalAcceptanceCheckboxes(
            termsAccepted: _termsAccepted,
            privacyAcknowledged: _privacyAcknowledged,
            enabled: !_busy,
            onTermsChanged: (value) =>
                setState(() => _termsAccepted = value ?? false),
            onPrivacyChanged: (value) =>
                setState(() => _privacyAcknowledged = value ?? false),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy || !_termsAccepted || !_privacyAcknowledged
                ? null
                : _accept,
            child: Text(_busy ? 'Salvando…' : 'Confirmar e continuar'),
          ),
          TextButton(
            onPressed: _busy
                ? null
                : () => context.read<AuthSession>().signOut(),
            child: const Text('Sair da conta'),
          ),
          if (_message != null) ...[
            const SizedBox(height: 8),
            Text(
              _message!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
    ),
  );
}
