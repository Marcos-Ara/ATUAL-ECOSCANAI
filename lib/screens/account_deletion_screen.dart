import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/account_deletion_service.dart';
import '../services/auth_session.dart';
import '../state/ecoscan_store.dart';

class AccountDeletionScreen extends StatefulWidget {
  const AccountDeletionScreen({super.key});

  @override
  State<AccountDeletionScreen> createState() => _AccountDeletionScreenState();
}

class _AccountDeletionScreenState extends State<AccountDeletionScreen> {
  bool _confirming = false;
  bool _busy = false;
  bool _completed = false;
  bool _signingOut = false;
  String? _message;

  Future<bool> _confirm(String email) async {
    final confirmation = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refreshDialog) => AlertDialog(
          title: const Text('Excluir a conta definitivamente?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Essa ação apaga a conta e os dados associados no EcoScan AI. '
                'Não será possível recuperar esse conteúdo depois.',
              ),
              const SizedBox(height: 16),
              Text('Para confirmar, digite EXCLUIR.'),
              const SizedBox(height: 8),
              TextField(
                controller: confirmation,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Confirmação',
                  hintText: 'EXCLUIR',
                ),
                onChanged: (_) => refreshDialog(() {}),
              ),
              const SizedBox(height: 8),
              Text(
                'Conta: $email',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Manter conta'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: confirmation.text.trim().toUpperCase() == 'EXCLUIR'
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: const Text('Excluir definitivamente'),
            ),
          ],
        ),
      ),
    );
    confirmation.dispose();
    return result == true;
  }

  Future<void> _deleteAccount() async {
    if (_busy || _confirming) return;
    final auth = context.read<AuthSession>();
    final store = context.read<EcoScanStore>();
    final account = auth.account;
    if (account == null) return;
    setState(() => _confirming = true);
    var confirmed = false;
    try {
      confirmed = await _confirm(account.email);
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
    if (!mounted || !confirmed) return;

    setState(() {
      _busy = true;
      _message = null;
    });
    var serverDeleted = false;
    var localFilesCleared = true;
    try {
      await AccountDeletionService().deleteCurrentAccount();
      serverDeleted = true;
      try {
        localFilesCleared = await store.clearDeletedAccountData(account.uid);
      } finally {
        await auth.clearLocalSessionAfterAccountDeletion();
      }
      if (mounted) {
        if (localFilesCleared) {
          setState(() {
            _completed = true;
            _message = 'Sua conta e os dados associados foram excluídos.';
          });
        } else {
          setState(
            () => _message =
                'A conta foi excluída, mas alguns dados locais não puderam ser removidos. Reinicie o app e fale com o suporte se algo continuar aparecendo.',
          );
        }
      }
    } catch (error) {
      if (serverDeleted) {
        await auth.clearLocalSessionAfterAccountDeletion();
      }
      if (mounted) {
        setState(() {
          _message = serverDeleted
              ? 'A conta foi excluída, mas alguns dados locais não puderam ser removidos. Reinicie o app e fale com o suporte se algo continuar aparecendo.'
              : error is AccountDeletionFailure
              ? error.message
              : 'Não foi possível concluir a exclusão. Tente novamente ou fale com o suporte.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOutForReauthentication() async {
    if (_busy || _signingOut) return;
    setState(() => _signingOut = true);
    final auth = context.read<AuthSession>();
    try {
      await auth.signOut();
    } catch (_) {
      await auth.clearLocalAuthSession();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'A sessão foi encerrada neste aparelho. Conecte-se à internet e entre novamente na sua conta para continuar.',
          ),
        ),
      );
    }
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
    if (mounted) setState(() => _signingOut = false);
  }

  void _finishDeletion() {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final email = context.watch<AuthSession>().account?.email;
    return PopScope(
      canPop: !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _busy) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Aguarde a conclusão da exclusão antes de sair.'),
            ),
          );
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Excluir conta')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Icon(
              Icons.delete_forever_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 14),
            Text(
              'Excluir conta e dados',
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            const Text(
              'A solicitação remove sua conta EcoScan, o histórico, as correções, '
              'as fotos privadas, as preferências sincronizadas e o registro '
              'auxiliar do Firebase. Os dados salvos somente neste aparelho '
              'também serão removidos.',
            ),
            const SizedBox(height: 12),
            const Text(
              'A exclusão é permanente. Registros que precisem ser mantidos por '
              'obrigação legal poderão ser retidos apenas pelo prazo exigido.',
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _completed
                  ? _finishDeletion
                  : _busy || _confirming || email == null
                  ? null
                  : _deleteAccount,
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
                padding: const EdgeInsets.all(16),
              ),
              icon: _completed
                  ? const Icon(Icons.check_circle_outline)
                  : _busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.delete_outline),
              label: Text(
                _completed
                    ? 'Concluir'
                    : _busy
                    ? 'Excluindo conta…'
                    : _confirming
                    ? 'Aguardando confirmação…'
                    : 'Excluir conta e dados',
              ),
            ),
            if (_message != null) ...[
              const SizedBox(height: 16),
              Text(
                _message!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _completed
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.error,
                ),
              ),
            ],
            if (_message?.startsWith('Sua sessão precisa ser renovada.') ==
                true) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy || _signingOut
                    ? null
                    : _signOutForReauthentication,
                child: const Text('Sair e entrar novamente'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
