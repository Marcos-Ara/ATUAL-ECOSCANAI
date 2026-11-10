import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/auth_session.dart';
import 'account_deletion_screen.dart';

class AccountSettingsScreen extends StatelessWidget {
  const AccountSettingsScreen({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  }

  Widget _group(BuildContext context, String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _row({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthSession>();
    return Scaffold(
      appBar: AppBar(title: const Text('Configurações e privacidade')),
      body: auth.account == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  'Entre em uma conta EcoScan para alterar e-mail, senha ou verificação em duas etapas.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                _group(context, 'Conta', [
                  _row(
                    icon: Icons.alternate_email,
                    title: 'Informações da conta',
                    subtitle: auth.account?.email ?? 'E-mail e confirmação',
                    onTap: () =>
                        _open(context, const AccountInformationScreen()),
                  ),
                  const Divider(height: 1, indent: 72),
                  _row(
                    icon: Icons.password_outlined,
                    title: 'Senha',
                    subtitle: auth.hasEmailPassword
                        ? 'Alterar sua senha de acesso'
                        : 'Definir senha para usar e-mail e Google na mesma conta',
                    onTap: () => _open(context, const PasswordSettingsScreen()),
                  ),
                ]),
                _group(context, 'Segurança e permissões', [
                  _row(
                    icon: Icons.security_outlined,
                    title: 'Verificação em duas etapas',
                    subtitle: 'Código de um app autenticador no próximo acesso',
                    onTap: () =>
                        _open(context, const TwoStepVerificationScreen()),
                  ),
                ]),
                _group(context, 'Dados e privacidade', [
                  _row(
                    icon: Icons.delete_forever_outlined,
                    title: 'Excluir conta e dados',
                    subtitle: 'Remover a conta permanentemente',
                    onTap: () => _open(context, const AccountDeletionScreen()),
                  ),
                ]),
                const SizedBox(height: 14),
                Text(
                  'As alterações de e-mail e segurança são processadas pelo Supabase Auth. O EcoScan não guarda sua senha nem o segredo do app autenticador.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
    );
  }
}

class AccountInformationScreen extends StatefulWidget {
  const AccountInformationScreen({super.key});

  @override
  State<AccountInformationScreen> createState() =>
      _AccountInformationScreenState();
}

class _AccountInformationScreenState extends State<AccountInformationScreen> {
  final _email = TextEditingController();
  bool _busy = false;
  String? _message;
  bool _error = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _changeEmail() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final changed = await context.read<AuthSession>().requestEmailChange(
        _email.text,
      );
      if (!mounted) return;
      _email.clear();
      setState(() {
        _message = changed
            ? 'Siga as confirmações enviadas pelo Supabase. Dependendo das configurações, pode ser necessário confirmar os dois endereços. O e-mail atual continua ativo até a conclusão.'
            : 'Esse já é o e-mail atual da sua conta.';
        _error = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error is AuthFailure
            ? error.toString()
            : 'Não foi possível solicitar a troca. Tente novamente.';
        _error = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthSession>();
    return Scaffold(
      appBar: AppBar(title: const Text('Informações da conta')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.email_outlined),
              title: const Text('E-mail atual'),
              subtitle: SelectableText(auth.account?.email ?? 'Não disponível'),
            ),
          ),
          if (auth.pendingEmailChange != null) ...[
            const SizedBox(height: 12),
            _SettingsMessage(
              'Aguardando confirmação de ${auth.pendingEmailChange}.',
              error: false,
            ),
          ],
          const SizedBox(height: 20),
          Text('Alterar e-mail', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Enviaremos um link de confirmação ao novo endereço. A troca só será concluída depois que você abrir esse link.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'Novo e-mail',
              hintText: 'voce@exemplo.com',
              prefixIcon: Icon(Icons.mark_email_unread_outlined),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _changeEmail,
            child: const Text('Enviar confirmação'),
          ),
          if (_busy) ...[
            const SizedBox(height: 14),
            const LinearProgressIndicator(),
          ],
          if (_message != null) ...[
            const SizedBox(height: 12),
            _SettingsMessage(_message!, error: _error),
          ],
        ],
      ),
    );
  }
}

class PasswordSettingsScreen extends StatefulWidget {
  const PasswordSettingsScreen({super.key});

  @override
  State<PasswordSettingsScreen> createState() => _PasswordSettingsScreenState();
}

class _PasswordSettingsScreenState extends State<PasswordSettingsScreen> {
  final _currentPassword = TextEditingController();
  final _emailCode = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  bool _verificationSent = false;
  String? _message;
  bool _error = false;

  @override
  void dispose() {
    _currentPassword.dispose();
    _emailCode.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final auth = context.read<AuthSession>();
    if ((auth.hasEmailPassword && _currentPassword.text.isEmpty) ||
        !_verificationSent ||
        _emailCode.text.trim().isEmpty ||
        _newPassword.text.length < 6 ||
        _newPassword.text != _confirmPassword.text) {
      setState(() {
        _message = !_verificationSent || _emailCode.text.trim().isEmpty
            ? 'Peça e informe o código enviado ao seu e-mail antes de alterar a senha.'
            : auth.hasEmailPassword
            ? 'Informe a senha atual e confirme uma nova senha com pelo menos 6 caracteres.'
            : 'Confirme uma senha com pelo menos 6 caracteres.';
        _error = true;
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (auth.hasEmailPassword) {
        await auth.changePassword(
          _currentPassword.text,
          _newPassword.text,
          emailVerificationCode: _emailCode.text,
        );
      } else {
        await auth.setInitialPassword(
          _newPassword.text,
          emailVerificationCode: _emailCode.text,
        );
      }
      if (!mounted) return;
      _currentPassword.clear();
      _emailCode.clear();
      _newPassword.clear();
      _confirmPassword.clear();
      _verificationSent = false;
      setState(() {
        _message = auth.hasEmailPassword
            ? 'Senha atualizada.'
            : 'Senha definida. Agora Google e e-mail usam a mesma conta e o mesmo histórico.';
        _error = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error is AuthFailure
            ? error.toString()
            : 'Não foi possível atualizar a senha. Tente novamente.';
        _error = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendVerificationCode(String email) async {
    if (_busy) return;
    final auth = context.read<AuthSession>();
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await auth.requestPasswordChangeVerification();
      if (!mounted) return;
      setState(() {
        _verificationSent = true;
        _message =
            'Enviamos um código para $email. Confira também a caixa de spam.';
        _error = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error is AuthFailure
            ? error.toString()
            : 'Não foi possível enviar o código agora. Tente novamente.';
        _error = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendRecoveryLink(String email) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await context.read<AuthSession>().resetPassword(email);
      if (!mounted) return;
      setState(() {
        _message = 'Enviamos um link de recuperação para $email.';
        _error = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error is AuthFailure
            ? error.toString()
            : 'Não foi possível enviar o link agora.';
        _error = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthSession>();
    final hasPassword = auth.hasEmailPassword;
    final email = auth.account?.email ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Senha')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            hasPassword ? 'Alterar senha' : 'Definir uma senha',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            hasPassword
                ? 'Use uma senha forte que você não utilize em outros serviços.'
                : 'Sua conta foi criada com um provedor. Defina uma senha para entrar com e-mail sem criar outro perfil.',
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Confirmar que é você',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text('Enviaremos um código de segurança para $email.'),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _busy || email.isEmpty
                        ? null
                        : () => _sendVerificationCode(email),
                    icon: const Icon(Icons.mark_email_read_outlined),
                    label: Text(
                      _verificationSent
                          ? 'Reenviar código por e-mail'
                          : 'Enviar código por e-mail',
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_verificationSent) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _emailCode,
              enabled: !_busy,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(8),
              ],
              decoration: const InputDecoration(
                labelText: 'Código recebido por e-mail',
                prefixIcon: Icon(Icons.mark_email_unread_outlined),
              ),
            ),
          ],
          if (hasPassword) ...[
            const SizedBox(height: 20),
            TextField(
              controller: _currentPassword,
              enabled: !_busy,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: const InputDecoration(
                labelText: 'Senha atual',
                prefixIcon: Icon(Icons.lock_open_outlined),
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _newPassword,
            enabled: !_busy,
            obscureText: !_showPassword,
            autofillHints: const [AutofillHints.newPassword],
            decoration: InputDecoration(
              labelText: 'Nova senha',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                onPressed: () => setState(() => _showPassword = !_showPassword),
                icon: Icon(
                  _showPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _confirmPassword,
            enabled: !_busy,
            obscureText: !_showPassword,
            decoration: const InputDecoration(
              labelText: 'Confirmar nova senha',
              prefixIcon: Icon(Icons.verified_user_outlined),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Use pelo menos 6 caracteres.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _busy || !_verificationSent ? null : _save,
            child: Text(
              hasPassword
                  ? 'Confirmar e atualizar senha'
                  : 'Confirmar e definir senha',
            ),
          ),
          if (hasPassword && email.isNotEmpty)
            TextButton(
              onPressed: _busy ? null : () => _sendRecoveryLink(email),
              child: const Text('Esqueci minha senha'),
            ),
          if (_busy) ...[
            const SizedBox(height: 14),
            const LinearProgressIndicator(),
          ],
          if (_message != null) ...[
            const SizedBox(height: 12),
            _SettingsMessage(_message!, error: _error),
          ],
        ],
      ),
    );
  }
}

class TwoStepVerificationScreen extends StatefulWidget {
  const TwoStepVerificationScreen({super.key});

  @override
  State<TwoStepVerificationScreen> createState() =>
      _TwoStepVerificationScreenState();
}

class _TwoStepVerificationScreenState extends State<TwoStepVerificationScreen> {
  List<Factor> _factors = const [];
  bool _loading = false;
  bool _factorsLoaded = false;
  bool _busy = false;
  String? _message;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadFactors());
  }

  Future<void> _loadFactors() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _message = null;
      _error = false;
    });
    try {
      final factors = await context
          .read<AuthSession>()
          .listVerifiedTotpFactors();
      if (!mounted) return;
      setState(() {
        _factors = factors;
        _factorsLoaded = true;
        _message = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _factors = const [];
        _factorsLoaded = false;
        _message = error is AuthFailure
            ? error.toString()
            : 'Não foi possível carregar seus autenticadores.';
        _error = true;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addAuthenticator() async {
    if (_busy) return;
    final auth = context.read<AuthSession>();
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final enrollment = await auth.beginTotpEnrollment();
      if (enrollment.totp == null) {
        await auth.discardTotpEnrollment(enrollment.id);
        throw const AuthFailure('MFA_ENROLLMENT');
      }
      if (!mounted) return;
      final enabled = await Navigator.push<bool>(
        context,
        MaterialPageRoute<bool>(
          builder: (_) => TotpEnrollmentScreen(enrollment: enrollment),
        ),
      );
      if (enabled == true) await _loadFactors();
      if (enabled != true) {
        await auth.discardTotpEnrollment(enrollment.id);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error is AuthFailure
            ? error.toString()
            : 'Não foi possível iniciar a verificação em duas etapas.';
        _error = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeAuthenticator(Factor factor) async {
    if (_busy) return;
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Desativar verificação?'),
        content: const Text(
          'Este autenticador deixará de proteger sua conta. Para concluir, sua sessão precisa estar confirmada com um código recente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Desativar'),
          ),
        ],
      ),
    );
    if (remove != true || !mounted) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await context.read<AuthSession>().removeTotpFactor(factor.id);
      await _loadFactors();
      if (!mounted) return;
      setState(() {
        _message = 'Autenticador removido.';
        _error = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error is AuthFailure
            ? error.toString()
            : 'Não foi possível remover o autenticador. Entre novamente e tente outra vez.';
        _error = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _factors.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Verificação em duas etapas')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    enabled ? Icons.verified_user : Icons.security_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          enabled ? 'Proteção ativada' : 'Proteja sua conta',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          enabled
                              ? 'Um código temporário será solicitado depois do Google ou da senha.'
                              : 'Além do Google ou da senha, será necessário um código de um app autenticador, como Google Authenticator, Microsoft Authenticator ou 1Password.',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (!_factorsLoaded)
            OutlinedButton.icon(
              onPressed: _busy ? null : _loadFactors,
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar carregar novamente'),
            )
          else if (enabled) ...[
            Text(
              'Apps autenticadores',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            ..._factors.map(
              (factor) => Card(
                child: ListTile(
                  leading: const Icon(Icons.phonelink_lock_outlined),
                  title: Text(
                    factor.friendlyName?.isNotEmpty == true
                        ? factor.friendlyName!
                        : 'App autenticador',
                  ),
                  subtitle: const Text('Código temporário de seis dígitos'),
                  trailing: IconButton(
                    tooltip: 'Remover autenticador',
                    onPressed: _busy
                        ? null
                        : () => _removeAuthenticator(factor),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _busy ? null : _addAuthenticator,
              icon: const Icon(Icons.add),
              label: const Text('Adicionar outro autenticador'),
            ),
          ] else
            FilledButton.icon(
              onPressed: _busy || _loading ? null : _addAuthenticator,
              icon: const Icon(Icons.shield_outlined),
              label: const Text('Ativar verificação em duas etapas'),
            ),
          if (_busy) ...[
            const SizedBox(height: 14),
            const LinearProgressIndicator(),
          ],
          if (_message != null) ...[
            const SizedBox(height: 14),
            _SettingsMessage(_message!, error: _error),
          ],
        ],
      ),
    );
  }
}

class TotpEnrollmentScreen extends StatefulWidget {
  const TotpEnrollmentScreen({required this.enrollment, super.key});

  final AuthMFAEnrollResponse enrollment;

  @override
  State<TotpEnrollmentScreen> createState() => _TotpEnrollmentScreenState();
}

class _TotpEnrollmentScreenState extends State<TotpEnrollmentScreen> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_busy) return;
    final code = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _message = 'Digite o código atual de seis dígitos.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await context.read<AuthSession>().verifyTotpEnrollment(
        factorId: widget.enrollment.id,
        code: code,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _message =
            'Código inválido ou expirado. Confira o horário do celular e tente o código mais recente.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final totp = widget.enrollment.totp;
    return Scaffold(
      appBar: AppBar(title: const Text('Configurar autenticador')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Adicione o EcoScan ao autenticador',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 10),
          const Text(
            'No app autenticador, escolha adicionar uma conta usando uma chave de configuração. Digite o nome EcoScan AI e informe esta chave. Guarde-a em segurança e não a compartilhe.',
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SelectableText(
                totp?.secret ?? '',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Depois de salvar a chave no autenticador, digite o código temporário que ele está mostrando. A proteção só será ativada quando o código for confirmado.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _code,
            enabled: !_busy,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: const InputDecoration(
              labelText: 'Código de seis dígitos',
              prefixIcon: Icon(Icons.password_outlined),
            ),
            onSubmitted: (_) => _verify(),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _verify,
            child: const Text('Confirmar e ativar'),
          ),
          if (_busy) ...[
            const SizedBox(height: 14),
            const LinearProgressIndicator(),
          ],
          if (_message != null) ...[
            const SizedBox(height: 12),
            _SettingsMessage(_message!, error: true),
          ],
        ],
      ),
    );
  }
}

class MfaChallengeScreen extends StatefulWidget {
  const MfaChallengeScreen({super.key});

  @override
  State<MfaChallengeScreen> createState() => _MfaChallengeScreenState();
}

class _MfaChallengeScreenState extends State<MfaChallengeScreen> {
  final _code = TextEditingController();
  List<Factor> _factors = const [];
  String? _factorId;
  String? _message;
  bool _loading = false;
  bool _loadFailed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadFactors());
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _loadFactors() async {
    if (_loading || _busy) return;
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final factors = await context
          .read<AuthSession>()
          .listVerifiedTotpFactors();
      if (!mounted) return;
      setState(() {
        _factors = factors;
        _factorId = factors.isEmpty ? null : factors.first.id;
        _loading = false;
        _loadFailed = false;
        if (factors.isEmpty) {
          _message =
              'Não foi possível localizar o autenticador desta conta. Entre novamente ou procure o suporte do projeto.';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _factors = const [];
        _factorId = null;
        _loading = false;
        _loadFailed = true;
        _message =
            'Não foi possível carregar seu autenticador. Confira a internet e tente novamente.';
      });
    }
  }

  Future<void> _verify() async {
    if (_busy) return;
    final code = _code.text.trim();
    if (_factorId == null || !RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _message = 'Digite o código atual de seis dígitos.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await context.read<AuthSession>().verifyTotpSignIn(
        factorId: _factorId!,
        code: code,
      );
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _message =
            'Código incorreto ou expirado. Tente o código mais recente do autenticador.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthSession>();
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Verificar sua identidade'),
          actions: [
            TextButton(
              onPressed: _busy ? null : auth.signOut,
              child: const Text('Sair'),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            const SizedBox(height: 20),
            Icon(
              Icons.shield_moon_outlined,
              size: 58,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 20),
            Text(
              'Digite o código do autenticador',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 10),
            const Text(
              'A conta tem a verificação em duas etapas ativada. Abra o app autenticador vinculado à sua conta.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else ...[
              if (_factors.length > 1)
                DropdownButtonFormField<String>(
                  initialValue: _factorId,
                  decoration: const InputDecoration(labelText: 'Autenticador'),
                  items: _factors
                      .map(
                        (factor) => DropdownMenuItem<String>(
                          value: factor.id,
                          child: Text(
                            factor.friendlyName?.isNotEmpty == true
                                ? factor.friendlyName!
                                : 'App autenticador',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _factorId = value),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: _code,
                enabled: !_busy && _factors.isNotEmpty,
                autofocus: true,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: const InputDecoration(
                  labelText: 'Código de seis dígitos',
                  prefixIcon: Icon(Icons.password_outlined),
                ),
                onSubmitted: (_) => _verify(),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy || _factors.isEmpty ? null : _verify,
                child: const Text('Continuar'),
              ),
            ],
            if (_busy) ...[
              const SizedBox(height: 14),
              const LinearProgressIndicator(),
            ],
            if (_message != null) ...[
              const SizedBox(height: 14),
              _SettingsMessage(_message!, error: true),
            ],
            if (_loadFailed) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _loading || _busy ? null : _loadFactors,
                icon: const Icon(Icons.refresh),
                label: const Text('Tentar carregar novamente'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SettingsMessage extends StatelessWidget {
  const _SettingsMessage(this.text, {required this.error});
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final color = error
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(text),
    );
  }
}
