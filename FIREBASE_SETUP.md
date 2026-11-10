# Publicar o EcoScan AI e proteger o Firebase

## Configuração atual do aplicativo

O EcoScan AI usa o Supabase para autenticação, banco de dados e arquivos privados. A cópia de dados do app para Firebase Authentication/Firestore está desativada em `config/mobile.json` (`FIREBASE_BACKUP_ENABLED: false`). O Firebase Hosting continua hospedando a versão web e as páginas legais.

As chaves `FIREBASE_API_KEY*` e IDs do Firebase presentes em uma configuração de cliente são identificadores públicos, não credenciais administrativas. Nunca inclua chave privada de conta de serviço, `service_role` do Supabase ou segredo OAuth no app, no repositório ou no ZIP distribuído.

## Bloquear o Firestore para clientes

As regras em `firebase/firestore.rules` negam toda leitura e gravação de clientes. Publique-as no projeto `ecoscanai-66682`, inclusive para bloquear sessões antigas:

```powershell
firebase.cmd deploy --only firestore:rules --project ecoscanai-66682
```

O app não precisa habilitar Firebase Authentication nem Firestore para o funcionamento atual. Não altere `FIREBASE_BACKUP_ENABLED` para `true` sem reabrir a revisão de segurança, atualizar as regras e testar a integração completa.

## Exclusão de contas e limpeza de registros legados

O endpoint de exclusão remove os dados privados do Supabase e também tenta limpar contas/documentos legados do Firebase. Para que a exclusão funcione no projeto publicado:

O bloqueio do Firestore acima vale para clientes do app. A limpeza de registros antigos é uma operação administrativa separada, executada no servidor pela Edge Function e autorizada por uma conta de serviço com permissões limitadas.

1. Aplique no SQL Editor do Supabase `supabase/migrations/202611100001_skip_ecoscan_recalc_during_account_deletion.sql`, depois das migrações anteriores.
2. Confirme que a migração de proteção por MFA `supabase/migrations/202611030001_exigir_mfa_em_dados_privados.sql` foi aplicada. A migração de correções sem foto `supabase/migrations/202610270001_correcoes_sem_foto.sql` também é necessária se o projeto usa esse recurso.
3. Configure nos segredos do projeto Supabase `FIREBASE_SERVICE_ACCOUNT` (JSON privado da conta de serviço), `FIREBASE_PROJECT_ID=ecoscanai-66682`, `SUPABASE_SERVICE_ROLE_KEY` e `CORS_ALLOWED_ORIGINS=https://ecoscanai-66682.web.app`. A chave da conta de serviço e a service role ficam somente no servidor.
4. Dê à conta de serviço somente as permissões necessárias para remover usuários do Firebase Authentication (`firebaseauth.users.delete`) e documentos do Firestore (`datastore.entities.delete`), mais permissões de leitura exigidas pelas APIs. Não use `Owner`.
5. Publique somente a função de exclusão:

   ```powershell
   supabase functions deploy delete-account --project-ref kekcfxoiyufskltnzlie
   ```

   `firebase-custom-token` não é necessário enquanto a cópia do app para Firebase estiver desativada.
6. Antes de distribuir, crie uma conta de teste e conclua uma exclusão de ponta a ponta. Se uma etapa falhar, a tela informa que a exclusão não foi concluída e permite tentar novamente.

A função remove objetos pelo Storage API dos buckets `ecoscan-account-data` e `ecoscan-training`; não apague linhas de `storage.objects` por SQL.

## Publicar a Web e os documentos

Gere a versão Web e publique no Hosting:

```powershell
flutter build web --release --no-web-resources-cdn --dart-define-from-file=config/mobile.json
firebase.cmd deploy --only hosting --project ecoscanai-66682
```

Depois da publicação, abra e confira estas páginas no domínio público:

- `https://ecoscanai-66682.web.app/privacy-policy.html`
- `https://ecoscanai-66682.web.app/terms-of-use.html`
- `https://ecoscanai-66682.web.app/cookies.html`
- `https://ecoscanai-66682.web.app/refunds.html`
- `https://ecoscanai-66682.web.app/account-deletion.html`

Cadastre a Política de Privacidade nas fichas das lojas. Para a Google Play, cadastre também o endereço de exclusão de conta na seção correspondente da Play Console. As declarações de coleta e compartilhamento nas lojas precisam refletir a versão efetivamente publicada.

## Build Android

Use a configuração de cliente de `config/mobile.json` e gere o APK:

```powershell
flutter build apk --release --dart-define-from-file=config/mobile.json
```

Configure assinatura de produção fora do ZIP, em ambiente seguro. Faça análise e testes no computador de build e instale o APK em aparelhos de teste antes de enviar à loja.
