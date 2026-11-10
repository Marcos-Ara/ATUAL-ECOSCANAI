import 'package:supabase_flutter/supabase_flutter.dart';

class AccountDeletionFailure implements Exception {
  const AccountDeletionFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class AccountDeletionService {
  AccountDeletionService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<void> deleteCurrentAccount() async {
    if (_client.auth.currentUser == null) {
      throw const AccountDeletionFailure(
        'Entre na sua conta novamente antes de solicitar a exclusão.',
      );
    }

    try {
      final response = await _client.functions.invoke(
        'delete-account',
        body: const {'confirmation': 'DELETE_MY_ACCOUNT'},
      );
      if (response.status != 200 ||
          response.data is! Map ||
          response.data['deleted'] != true) {
        throw const AccountDeletionFailure(
          'Não foi possível concluir a exclusão. Tente novamente ou fale com o suporte.',
        );
      }
    } on FunctionException catch (error) {
      final details = error.details;
      final code = details is Map ? details['error']?.toString() : null;
      throw AccountDeletionFailure(_messageFor(code));
    } on AccountDeletionFailure {
      rethrow;
    } catch (_) {
      throw const AccountDeletionFailure(
        'Não foi possível concluir a exclusão. Verifique a conexão e tente novamente.',
      );
    }
  }

  static String _messageFor(String? code) => switch (code) {
    'mfa_required' =>
      'Sua sessão precisa ser renovada. Saia, entre novamente e conclua a verificação em duas etapas antes de solicitar a exclusão.',
    'reauthentication_required' =>
      'Sua sessão precisa ser renovada. Saia, entre novamente e volte para solicitar a exclusão.',
    'server_not_configured' =>
      'A exclusão ainda não está configurada no servidor. Fale com o suporte.',
    'invalid_supabase_session' =>
      'Sua sessão precisa ser renovada. Saia, entre novamente e volte para solicitar a exclusão.',
    _ =>
      'Não foi possível concluir a exclusão. Tente novamente ou fale com o suporte.',
  };
}
