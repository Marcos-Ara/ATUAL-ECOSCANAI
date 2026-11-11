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
- Termos de Uso e Política de Privacidade com confirmação explícita no cadastro; versões atualizadas pedem nova confirmação.
- Exclusão da conta e dos dados associados pelo app, com uma página web de solicitação para a Google Play.
- Canal de suporte, versão do app e tela de créditos/licenças em Configurações.

Os documentos também ficam em páginas públicas no mesmo domínio do app:

- Política de Privacidade: `https://ecoscanai-66682.web.app/privacy-policy.html`.
- Termos de Uso: `https://ecoscanai-66682.web.app/terms-of-use.html`.
- Cookies e armazenamento: `https://ecoscanai-66682.web.app/cookies.html`.
- Cancelamento e reembolso: `https://ecoscanai-66682.web.app/refunds.html`.
- Exclusão de conta: `https://ecoscanai-66682.web.app/account-deletion.html`.

Informe a URL pública da Política de Privacidade nas fichas do Google Play e da App Store. A URL de exclusão deve ser cadastrada também na seção de segurança de dados da Play Console.

## Como os dados são salvos

- **Supabase é a fonte principal da conta.** Supabase Auth mantém o login; o Postgres guarda leituras, correções, preferências e conquistas; o Storage privado `ecoscan-account-data` guarda fotos de perfil, leituras e correções. `ecoscan-training` recebe imagens somente quando a pessoa envia uma amostra com consentimento.
- **Firebase Hosting publica a versão Web.** A integração do app com Firebase Auth/Firestore está desativada. Os dados da conta ficam no Supabase; documentos legados do Firestore são removidos pelo fluxo de exclusão.
- **Firebase Storage não é usado.** As fotos ficam no Storage privado do Supabase. Os registros sem foto também podem ser sincronizados.
- **Sem internet:** o modo visitante abre sem conta e mantém histórico e preferências neste aparelho. Uma sessão de conta já iniciada também guarda leituras, configurações e confirmações de documentos localmente para sincronizar depois. Entrar ou criar uma conta e sincronizar com a nuvem exigem conexão. A classificação no Android usa o modelo incluído; o scanner web pode precisar baixar bibliotecas de análise. Apagar ou desinstalar o app antes da sincronização pode remover alterações pendentes.

As alterações são enviadas em segundo plano. Depois da confirmação do Supabase, o app remove do cache local a cópia completa sincronizada e mantém apenas as pendências. Ao entrar de novo na mesma conta, os dados são restaurados. Uma restauração não dispara novamente avisos de conquistas já obtidas.

## Conta e segurança

Em **Meu perfil → Configurações e privacidade**, você pode alterar o e-mail, atualizar ou definir uma senha e configurar a verificação em duas etapas. Para trocar ou definir uma senha, o app envia um código de reautenticação ao e-mail confirmado e só envia a alteração depois que esse código é informado. Dependendo das opções de segurança do projeto, a troca de e-mail pode pedir confirmação tanto no endereço atual quanto no novo.

A verificação em duas etapas usa códigos temporários TOTP de um app autenticador. Ao ativá-la, o app solicita o código depois do login com Google ou e-mail e senha. O segredo de configuração é exibido apenas durante o cadastro, não é salvo pelo EcoScan e não deve ser compartilhado. Você pode adicionar um segundo autenticador como alternativa de recuperação. Se perder acesso a todos os autenticadores, será necessário recuperar a conta pelo processo configurado no projeto Supabase.

Para que a proteção valha também para consultas diretas ao banco e aos arquivos privados, aplique uma vez no projeto ativo a migração `supabase/migrations/202611030001_exigir_mfa_em_dados_privados.sql` depois das migrações anteriores. Ela mantém as permissões de cada pessoa e acrescenta a exigência de sessão AAL2 para contas que ativaram um fator verificado. Não execute o SQL de instalação inicial num banco que já contém dados.

No painel Supabase, mantenha habilitadas as operações de cadastro e verificação de fatores TOTP. Se a opção de verificação estiver desabilitada no projeto, a ativação pelo app não será concluída.

Para reforçar a troca de senha no próprio servidor, em **Authentication → Settings → Security and Protection**, habilite **Secure password change / Require reauthentication**. A entrega do código depende de e-mail confirmado e de um serviço de e-mail funcional no Supabase.

Em **Meu perfil → Configurações e privacidade → Excluir conta e dados**, a pessoa confirma a exclusão antes de remover a conta Supabase, os arquivos privados dos buckets da conta e treinamento, o documento auxiliar e a identidade Firebase, além das cópias locais deste aparelho. A Edge Function `delete-account` coordena essas remoções usando credenciais que ficam somente no servidor. Publique e configure-a conforme [FIREBASE_SETUP.md](FIREBASE_SETUP.md) antes de habilitar a exclusão em produção.

A página web para pedidos de exclusão é `https://ecoscanai-66682.web.app/account-deletion.html`. Informe esse endereço na seção de exclusão de dados da Play Console. O pedido também pode ser encaminhado ao suporte em `mmmarcosviniciusaraujo@gmail.com`.

Os documentos legais do app são implementações técnicas iniciais baseadas nos serviços identificados no código. Confirme antes da publicação a identidade/qualificação do controlador, bases legais, prazos de retenção, regiões dos provedores e respostas operacionais com assessoria jurídica; não publique declarações que não correspondam à configuração real do serviço.

## Web e app

O Android e o Web são compilados da mesma base Flutter e usam o mesmo projeto Supabase. Entrando com a mesma conta, leituras, correções, foto de perfil e preferências são sincronizadas entre aparelhos. A aceitação de Termos e Política também usa a mesma tela nas duas plataformas; quando estiver offline, ela fica na fila local e é enviada ao Supabase ao reconectar. A sincronização exige conexão e as migrações Supabase correspondentes; sem conta, os dados permanecem locais.

As telas de perfil e conta usam a mesma implementação nas duas plataformas. O scanner também está disponível no Web, mas o motor de detecção varia: o Android executa YOLO pelo runtime nativo, enquanto o navegador usa TensorFlow.js, pois o plugin YOLO/TFLite do app não executa em navegadores. Câmera, permissões e resultados podem variar conforme o aparelho e o navegador.

O site publicado usa `https://ecoscanai-66682.web.app`. Uma nova publicação no Firebase Hosting atualiza esse mesmo endereço; não é necessário criar um link diferente. O predeploy do Hosting chama `tool/build_web.mjs`, gera `build/web` com a configuração do app e interrompe a publicação caso o build falhe.

## Configuração Firebase

Os identificadores Android e Web ficam em `config/mobile.json`. A integração Firebase Auth/Firestore fica desativada no app publicado para evitar uma cópia adicional de dados privados. O Firebase Hosting continua servindo o app web e as páginas públicas. Consulte `FIREBASE_SETUP.md` para publicar as regras que bloqueiam acesso aos dados antigos e manter a exclusão de contas legadas.

As regras do Firestore negam todas as leituras e gravações do cliente. Publique-as para bloquear tokens antigos: `firebase.cmd deploy --only firestore:rules --project ecoscanai-66682`.

O Firebase Admin continua sendo usado somente no servidor para remover contas/documentos legados. Não inclua chave privada de conta de serviço no app ou no ZIP.

## Supabase

A exportação de esquema recebida foi usada apenas para conferência e não foi executada. Não remova tabelas ou buckets existentes. Para permitir salvar correções sem foto, aplique uma vez no SQL Editor do Supabase a migração `supabase/migrations/202610270001_correcoes_sem_foto.sql`. A migração de MFA descrita acima também deve ser aplicada ao banco ativo para proteger dados privados após o usuário ativar o autenticador.

Para um projeto Supabase realmente novo, siga `supabase/INSTALAR_BANCO_DO_ZERO.md` e use o SQL consolidado atualizado. Aprovar uma amostra não treina o YOLO automaticamente: revisão, treinamento, avaliação e publicação do modelo continuam sendo etapas separadas.

A exclusão de conta exige aplicar `supabase/migrations/202611100001_skip_ecoscan_recalc_during_account_deletion.sql` depois das migrações anteriores. Ela impede que gatilhos de pontos e conquistas recriem linhas durante a exclusão do usuário. Se a migração de MFA ainda não estiver no banco ativo, aplique também `supabase/migrations/202611030001_exigir_mfa_em_dados_privados.sql`; aplique `supabase/migrations/202610270001_correcoes_sem_foto.sql` se usar correções sem imagem. Publique `delete-account` e configure os segredos de servidor conforme [FIREBASE_SETUP.md](FIREBASE_SETUP.md). A cópia Firebase do app permanece desligada, e `firebase-custom-token` não precisa ser publicada.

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

O APK sai em `build/app/outputs/flutter-apk/app-release.apk`; a Web sai em `build/web`. O predeploy do Firebase chama `tool/build_web.mjs` e gera a Web antes de publicar. No PowerShell, defina `FLUTTER_ROOT` e rode `firebase.cmd deploy --only hosting --project ecoscanai-66682`.

## Segurança e distribuição

A chave pública Supabase e as opções públicas Firebase ficam na configuração do app. Nunca coloque `service_role`, segredo OAuth ou JSON privado de conta de serviço no projeto distribuído. `FIREBASE_SERVICE_ACCOUNT` deve existir somente nos Secrets da Edge Function do Supabase. O modelo YOLOE incluído tem licença própria; consulte `assets/models/ULTRALYTICS_LICENSE.txt` antes de redistribuir o app.
