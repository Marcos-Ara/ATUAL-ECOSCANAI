# Bem-vindo ao EcoScan AI 🌱

O **EcoScan AI** é um projeto feito para ajudar você a reconhecer resíduos, aprender como separá-los e encontrar EcoPontos próximos. Aponte a câmera para um objeto ou escolha uma imagem e veja uma sugestão de identificação e descarte.

No Android, a análise usa o detector **YOLOE-26n** preparado para as classes do EcoScan, com alternativas de análise para ampliar a compatibilidade. A inteligência artificial pode errar: confira o resultado antes de descartar o material. O app também reúne mapa de EcoPontos, histórico das análises, correções e preferências da conta.

**Venha testar, compartilhar suas sugestões e ajudar este projeto a crescer.** Cada teste e cada correção contribuem para uma experiência melhor e para um descarte mais consciente.

## O que você encontra no app

- Scanner de resíduos por câmera e galeria.
- Orientações sobre materiais e descarte.
- Mapa de EcoPontos e consulta dos materiais recebidos.
- Histórico, correções, conquistas e preferências.
- Perfil com troca de foto e nome.
- Login com Google ou e-mail e senha na mesma conta Supabase, quando os métodos estiverem vinculados ao mesmo usuário.
- Configurações de conta para alterar e-mail, senha e ativar verificação em duas etapas.
- Sincronização de leituras, correções, preferências e foto de perfil entre aparelhos.

## Como os dados são salvos

- **Supabase é a fonte principal da conta.** Supabase Auth mantém o login; o Postgres guarda leituras, correções, preferências e conquistas; o Storage privado `ecoscan-account-data` guarda fotos de perfil, leituras e correções. `ecoscan-training` recebe imagens somente quando a pessoa envia uma amostra com consentimento.
- **Firebase Hosting publica a versão Web.** Firestore guarda um documento substituível com metadados da ação mais recente da conta. Ele não recebe o histórico inteiro nem bytes de fotos e não substitui o Supabase.
- **Firebase Storage não é usado.** As fotos ficam no Storage privado do Supabase. Os registros sem foto também podem ser sincronizados.
- **Sem conta:** os dados ficam neste aparelho. Sem internet, ações de conta ainda não confirmadas ficam temporariamente em uma fila local. Ações que nunca chegaram ao servidor não podem ser recuperadas após apagar ou desinstalar o app.

As alterações são enviadas em segundo plano. Depois da confirmação do Supabase, o app remove do cache local a cópia completa sincronizada e mantém apenas as pendências. Ao entrar de novo na mesma conta, os dados são restaurados. Uma restauração não dispara novamente avisos de conquistas já obtidas.

## Conta e segurança

Em **Meu perfil → Configurações e privacidade**, você pode alterar o e-mail, atualizar ou definir uma senha e configurar a verificação em duas etapas. Dependendo das opções de segurança do projeto, a troca de e-mail pode pedir confirmação tanto no endereço atual quanto no novo.

A verificação em duas etapas usa códigos temporários TOTP de um app autenticador. Ao ativá-la, o app solicita o código depois do login com Google ou e-mail e senha. O segredo de configuração é exibido apenas durante o cadastro, não é salvo pelo EcoScan e não deve ser compartilhado. Você pode adicionar um segundo autenticador como alternativa de recuperação. Se perder acesso a todos os autenticadores, será necessário recuperar a conta pelo processo configurado no projeto Supabase.

Para que a proteção valha também para consultas diretas ao banco e aos arquivos privados, aplique uma vez no projeto ativo a migração `supabase/migrations/202611030001_exigir_mfa_em_dados_privados.sql` depois das migrações anteriores. Ela mantém as permissões de cada pessoa e acrescenta a exigência de sessão AAL2 para contas que ativaram um fator verificado. Não execute o SQL de instalação inicial num banco que já contém dados.

No painel Supabase, mantenha habilitadas as operações de cadastro e verificação de fatores TOTP. Se a opção de verificação estiver desabilitada no projeto, a ativação pelo app não será concluída.

## Configuração Firebase

Os identificadores Android e Web ficam em `config/mobile.json`. A integração Firebase está desativada por padrão até habilitar Firebase Authentication e Firestore, publicar as regras e configurar a função segura de token no Supabase. Consulte `FIREBASE_SETUP.md` para ativá-la. Não é necessário criar Firebase Storage ou habilitar faturamento para fotos.

O app inicializa o Firebase com `FirebaseOptions` e `--dart-define-from-file`; não precisa mover `google-services.json` para `android/app` nem aplicar o plug-in Gradle Google Services. Não inclua chave privada de conta de serviço no app ou no ZIP.

## Supabase

A exportação de esquema recebida foi usada apenas para conferência e não foi executada. Não remova tabelas ou buckets existentes. Para permitir salvar correções sem foto, aplique uma vez no SQL Editor do Supabase a migração `supabase/migrations/202610270001_correcoes_sem_foto.sql`. A migração de MFA descrita acima também deve ser aplicada ao banco ativo para proteger dados privados após o usuário ativar o autenticador.

Para um projeto Supabase realmente novo, siga `supabase/INSTALAR_BANCO_DO_ZERO.md` e use o SQL consolidado atualizado. Aprovar uma amostra não treina o YOLO automaticamente: revisão, treinamento, avaliação e publicação do modelo continuam sendo etapas separadas.

## Abrir e verificar no Windows

Extraia o ZIP e abra a pasta que contém `pubspec.yaml`. No PowerShell, ajuste `FLUTTER_ROOT` para a instalação Flutter do computador e execute:

```powershell
$env:FLUTTER_ROOT = 'C:\Users\ANHANGUERA\develop\flutter'
$flutter = Join-Path $env:FLUTTER_ROOT 'bin\flutter.bat'
& $flutter pub get
& $flutter analyze
& $flutter test
```

Para gerar Android e Web:

```powershell
& $flutter build apk --release --dart-define-from-file=config/mobile.json
& $flutter build web --release --no-web-resources-cdn --dart-define-from-file=config/mobile.json
```

O APK sai em `build/app/outputs/flutter-apk/app-release.apk`; a Web sai em `build/web`. Publique o Hosting depois de gerar a Web com `firebase.cmd deploy --only hosting --project ecoscanai-66682`.

## Segurança e distribuição

A chave pública Supabase e as opções públicas Firebase ficam na configuração do app. Nunca coloque `service_role`, segredo OAuth ou JSON privado de conta de serviço no projeto distribuído. `FIREBASE_SERVICE_ACCOUNT` deve existir somente nos Secrets da Edge Function do Supabase. O modelo YOLOE incluído tem licença própria; consulte `assets/models/ULTRALYTICS_LICENSE.txt` antes de redistribuir o app.
