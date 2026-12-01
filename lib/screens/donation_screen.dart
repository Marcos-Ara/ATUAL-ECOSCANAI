import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/app_config.dart';
import '../services/auth_session.dart';
import '../services/pix_code.dart';
import '../widgets/google_sign_in_action.dart';
import '../widgets/legal_acceptance_checkboxes.dart';

class DonationScreen extends StatefulWidget {
  const DonationScreen({super.key});

  @override
  State<DonationScreen> createState() => _DonationScreenState();
}

class _DonationScreenState extends State<DonationScreen> {
  final _amountController = TextEditingController();
  bool _termsAccepted = false;
  bool _privacyAcknowledged = false;
  bool _googleLaunchBusy = false;
  bool _copyBusy = false;
  String? _pixPayload;
  String? _amountError;
  String? _copiedAmount;

  static const _suggestedAmounts = <(String, String)>[
    ('R\$ 5', '5,00'),
    ('R\$ 10', '10,00'),
    ('R\$ 20', '20,00'),
    ('R\$ 30', '30,00'),
    ('R\$ 50', '50,00'),
    ('R\$ 100', '100,00'),
  ];

  bool get _legalAccepted => _termsAccepted && _privacyAcknowledged;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  bool _isGoogleDonor(AuthSession auth) {
    return auth.hasGoogleIdentity;
  }

  void _updatePayload(String rawAmount) {
    try {
      final normalized = PixCode.normalizeAmount(rawAmount);
      setState(() {
        _pixPayload = PixCode.createCopyPaste(normalized);
        _amountError = null;
        _copiedAmount = null;
      });
    } on FormatException catch (error) {
      setState(() {
        _pixPayload = null;
        _amountError = error.message;
        _copiedAmount = null;
      });
    }
  }

  Future<void> _selectAmount(String amount) async {
    _amountController.text = amount;
    _updatePayload(amount);
    if (_pixPayload != null) await _copyPix();
  }

  Future<void> _copyPix() async {
    final payload = _pixPayload;
    if (payload == null || _copyBusy) return;
    setState(() => _copyBusy = true);
    try {
      await Clipboard.setData(ClipboardData(text: payload));
      if (!mounted) return;
      setState(() {
        _copiedAmount = PixCode.field(payload, '54');
        _copyBusy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pix copiado. Abra seu banco e confira o valor e o recebedor.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _copyBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível copiar o Pix. Tente novamente.'),
        ),
      );
    }
  }

  Future<void> _signInWithGoogle(AuthSession auth) async {
    if (_googleLaunchBusy || auth.googleBusy) return;
    if (!_legalAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Aceite os Termos e confirme a leitura da Política para entrar com Google.',
          ),
        ),
      );
      return;
    }
    setState(() => _googleLaunchBusy = true);
    try {
      await auth.signInGoogle(legalDocumentsAccepted: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is AuthFailure
                  ? error.toString()
                  : 'Não foi possível abrir o Google. Tente novamente.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _googleLaunchBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthSession>();
    final isGoogleDonor = _isGoogleDonor(auth);
    return Scaffold(
      appBar: AppBar(title: const Text('Apoiar o EcoScan AI')),
      body: SafeArea(
        child: isGoogleDonor
            ? _buildDonationForm(context)
            : _buildGoogleGate(context, auth),
      ),
    );
  }

  Widget _buildGoogleGate(BuildContext context, AuthSession auth) {
    final hasOtherAccount = auth.account != null && !auth.isGuest;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 58,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                hasOtherAccount
                    ? 'Entre com Google para apoiar'
                    : 'Apoie o EcoScan AI',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                hasOtherAccount
                    ? 'A conta aberta está conectada por outro método. Saia dela em Configurações e entre usando Google para acessar a doação.'
                    : 'Para abrir a área de doação, entre com sua conta Google. A transferência Pix será feita por você no seu banco.',
                textAlign: TextAlign.center,
              ),
              if (!hasOtherAccount) ...[
                const SizedBox(height: 20),
                LegalAcceptanceCheckboxes(
                  termsAccepted: _termsAccepted,
                  privacyAcknowledged: _privacyAcknowledged,
                  enabled: !_googleLaunchBusy && !auth.googleBusy,
                  onTermsChanged: (value) =>
                      setState(() => _termsAccepted = value ?? false),
                  onPrivacyChanged: (value) =>
                      setState(() => _privacyAcknowledged = value ?? false),
                ),
                const SizedBox(height: 12),
                GoogleSignInAction(
                  busy: _googleLaunchBusy || auth.googleBusy,
                  ready: auth.googleReady,
                  onPressed: () => _signInWithGoogle(auth),
                ),
              ],
              const SizedBox(height: 18),
              const Text(
                'O EcoScan não recebe seus dados bancários nem realiza o pagamento.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDonationForm(BuildContext context) {
    final theme = Theme.of(context);
    final payload = _pixPayload;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Icon(
          Icons.volunteer_activism_outlined,
          size: 54,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(height: 12),
        Text(
          'Ajude o projeto a crescer',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        const Text(
          'Sua contribuição apoia a manutenção e o desenvolvimento do EcoScan AI.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text('PIX · Nubank', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                const Text(
                  'Recebedor: MARCOS',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Escolha um valor. O código copiado já leva essa quantia para o app do seu banco.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('Escolha um valor', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            for (final amount in _suggestedAmounts)
              ActionChip(
                label: Text(amount.$1),
                onPressed: _copyBusy ? null : () => _selectAmount(amount.$2),
              ),
          ],
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          decoration: InputDecoration(
            labelText: 'Ou digite outro valor (R\$)',
            hintText: 'Ex.: 12,50',
            prefixIcon: const Icon(Icons.payments_outlined),
            errorText: _amountError,
          ),
          onChanged: _updatePayload,
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: payload == null || _copyBusy ? null : _copyPix,
          icon: const Icon(Icons.copy_rounded),
          label: Text(
            payload == null
                ? 'Copiar Pix'
                : 'Copiar Pix de R\$ ${PixCode.field(payload, '54')!.replaceAll('.', ',')}',
          ),
        ),
        if (payload != null) ...[
          const SizedBox(height: 12),
          SelectableText(
            payload,
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          if (_copiedAmount != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Pix de R\$ ${_copiedAmount!.replaceAll('.', ',')} copiado.',
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.primary),
              ),
            ),
        ],
        const SizedBox(height: 14),
        const Text(
          'Antes de confirmar no Nubank, confira o recebedor MARCOS e o valor.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 12),
        Text(
          'Versão ${AppConfig.appVersion}',
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall,
        ),
      ],
    );
  }
}
