import 'legal_document_versions.dart';

enum LegalDocumentKind { privacy, terms, cookies, refunds }

class LegalDocumentSection {
  const LegalDocumentSection(this.heading, this.body);

  final String heading;
  final String body;
}

class LegalDocument {
  const LegalDocument({
    required this.title,
    required this.version,
    required this.updatedAt,
    required this.sections,
  });

  final String title;
  final String version;
  final String updatedAt;
  final List<LegalDocumentSection> sections;
}

abstract final class LegalDocuments {
  static const controller = 'Marcos Vinicius Araujo Silva';
  static const contactEmail = 'mmmarcosviniciusaraujo@gmail.com';
  static const termsVersion = LegalDocumentVersions.terms;
  static const privacyVersion = LegalDocumentVersions.privacy;
  static const updatedAt = LegalDocumentVersions.updatedAt;

  static const privacy = LegalDocument(
    title: 'Política de Privacidade',
    version: privacyVersion,
    updatedAt: updatedAt,
    sections: [
      LegalDocumentSection(
        'Responsável e contato',
        'O responsável pelo tratamento de dados no EcoScan AI é '
            '$controller. Para suporte, privacidade, exercício dos seus '
            'direitos ou pedidos relativos aos dados, escreva para '
            '$contactEmail.',
      ),
      LegalDocumentSection(
        'Dados tratados',
        'A conta pode incluir nome, e-mail, identificador de usuário e dados '
            'de autenticação. O app não guarda sua senha em texto aberto. '
            'Quando você usa os recursos, podemos tratar análises salvas '
            '(material identificado, categoria, confiança do modelo, data, '
            'orientação de descarte e, quando disponível, localização), '
            'correções enviadas, fotos escolhidas para salvar, foto e nome do '
            'perfil, preferências, conquistas e versões dos documentos legais '
            'aceitos. No modo visitante, histórico e preferências ficam no '
            'aparelho. Alterações ainda não sincronizadas permanecem no '
            'armazenamento local até que a conexão volte.',
      ),
      LegalDocumentSection(
        'Correções e treinamento',
        'Uma correção pode ficar salva privadamente na sua conta. Ela só é '
            'enviada ao conjunto de amostras de treinamento quando você '
            'seleciona as amostras e confirma esse envio. A aprovação de uma '
            'amostra não treina nem publica um modelo automaticamente. Se uma '
            'amostra vier a ser desidentificada e integrada a um modelo '
            'publicado, pode não ser possível localizar e retirar essa '
            'contribuição dos parâmetros do modelo.',
      ),
      LegalDocumentSection(
        'Como os dados são usados',
        'Usamos os dados para criar e proteger sua conta, sincronizar '
            'histórico, correções, preferências e fotos, exibir o mapa de '
            'EcoPontos, processar recursos escolhidos por você e atender '
            'solicitações de suporte e privacidade. A localização é solicitada '
            'quando você usa um recurso que depende dela. O envio de imagens '
            'para treinamento depende de uma confirmação separada.',
      ),
      LegalDocumentSection(
        'Serviços que recebem dados',
        'O Supabase fornece autenticação, banco de dados e armazenamento '
            'privado de dados da conta. O Google Firebase fornece hospedagem '
            'da versão web. A versão atual do app não envia dados da conta '
            'para Firebase Authentication ou Firestore; documentos de versões '
            'anteriores são removidos no fluxo de exclusão da conta. O login '
            'Google compartilha os dados necessários para autenticação com '
            'o Supabase. O '
            'mapa usa serviços de tiles do OpenFreeMap/Esri e dados de '
            'EcoPontos do GeoSampa. A versão web baixa bibliotecas de análise '
            'do jsDelivr. Esses provedores podem receber dados técnicos de '
            'conexão conforme seus serviços e políticas.',
      ),
      LegalDocumentSection(
        'Anúncios, cookies e armazenamento local',
        'A versão do app revisada não inclui SDK de anúncios nem ferramenta '
            'de analytics comportamental. O navegador e o app usam '
            'armazenamento essencial para manter a sessão, preferências, '
            'dados do modo visitante e alterações pendentes de sincronização. '
            'Se você apagar esses dados antes da sincronização, as alterações '
            'locais podem ser perdidas. Consulte também “Cookies e '
            'Rastreamento” nas configurações.',
      ),
      LegalDocumentSection(
        'Armazenamento, retenção e exclusão',
        'Os dados sincronizados ficam nos serviços descritos acima enquanto '
            'a conta for mantida. Não há um prazo único de retenção para '
            'todos os dados: ele depende da finalidade, da atividade da conta '
            'e de obrigações legais. Você pode iniciar a exclusão da conta e '
            'dos dados associados nas configurações do app ou em '
            'https://ecoscanai-66682.web.app/account-deletion.html. A '
            'solicitação remove os registros da conta e arquivos privados sob '
            'nosso controle. Dados que precisem ser retidos por obrigação '
            'legal poderão ser mantidos pelo período exigido. Cópias técnicas '
            'de segurança dos provedores podem persistir temporariamente '
            'conforme os ciclos de retenção deles. Dados do modo visitante '
            'podem ser apagados nas configurações locais do app.',
      ),
      LegalDocumentSection(
        'Seus direitos',
        'Você pode solicitar confirmação e acesso aos dados, correção, '
            'anonimização, bloqueio ou eliminação quando aplicável, '
            'informações sobre compartilhamento e finalidade, portabilidade, '
            'revisão de decisões automatizadas e revogação de consentimentos. '
            'Encerre também sua conta pelo app ou pela página de exclusão. Envie '
            'outros pedidos para $contactEmail. '
            'Responderemos com as providências ou explicaremos eventual '
            'impedimento legal.',
      ),
      LegalDocumentSection(
        'Segurança e transferências',
        'Aplicamos controles de acesso e usamos os mecanismos de segurança '
            'dos provedores. Serviços de nuvem podem processar dados em '
            'regiões fora do Brasil, conforme a configuração do projeto e os '
            'termos dos provedores; as transferências aplicáveis seguem as '
            'garantias previstas na legislação.',
      ),
      LegalDocumentSection(
        'Permissões do aparelho',
        'Câmera, galeria e localização são solicitadas quando um recurso '
            'precisa delas. Você pode negar a permissão; nesse caso, o recurso '
            'correspondente pode não funcionar, mas outros recursos '
            'independentes continuam disponíveis.',
      ),
      LegalDocumentSection(
        'Atualizações desta política',
        'Podemos atualizar este texto quando o app ou seus serviços mudarem. '
            'A versão e a data de atualização ficam indicadas acima. Se uma '
            'mudança exigir novo aceite, o app solicitará esse aceite antes '
            'de continuar o fluxo correspondente.',
      ),
    ],
  );

  static const terms = LegalDocument(
    title: 'Termos de Uso',
    version: termsVersion,
    updatedAt: updatedAt,
    sections: [
      LegalDocumentSection(
        'Sobre o EcoScan AI',
        'O EcoScan AI ajuda a identificar resíduos, consultar orientações de '
            'descarte e localizar EcoPontos. O uso do app implica a aceitação '
            'destes Termos de Uso e a leitura da Política de Privacidade.',
      ),
      LegalDocumentSection(
        'Resultados de inteligência artificial',
        'As identificações e orientações são sugestões automatizadas e '
            'podem estar incorretas ou incompletas. Confira o material, as '
            'regras locais e as orientações do ponto de coleta antes de '
            'descartar resíduos. O app não substitui avaliação técnica ou '
            'informação oficial do serviço de coleta.',
      ),
      LegalDocumentSection(
        'Conta e segurança',
        'Mantenha seus dados de contato atualizados e proteja seus meios de '
            'acesso. Você pode usar o modo visitante sem sincronização de '
            'conta. A exclusão da conta pode ser iniciada dentro do app ou em '
            'https://ecoscanai-66682.web.app/account-deletion.html; ela remove '
            'os dados associados sob nosso controle, ressalvadas retenções '
            'exigidas por lei.',
      ),
      LegalDocumentSection(
        'Conteúdo enviado',
        'Envie somente fotos e informações que você tenha direito de usar. '
            'O envio de correções para melhoria do modelo é opcional e exige '
            'confirmação separada. Não inclua senhas, documentos ou dados '
            'pessoais de terceiros nas observações.',
      ),
      LegalDocumentSection(
        'Uso permitido',
        'Não use o app para violar leis, interferir nos serviços, tentar '
            'acessar contas ou dados de outras pessoas, nem enviar conteúdo '
            'ilegal, enganoso ou que viole direitos de terceiros. Podemos '
            'restringir contas em caso de abuso ou risco à segurança, '
            'observados os direitos aplicáveis.',
      ),
      LegalDocumentSection(
        'Disponibilidade e serviços de terceiros',
        'Recursos podem depender de internet, permissões, aparelhos '
            'compatíveis e serviços de terceiros. O modo visitante permite '
            'usar recursos locais e salvar o histórico neste dispositivo sem '
            'internet. Uma sessão de conta já iniciada também pode guardar '
            'alterações localmente e sincronizá-las depois. Criar conta, entrar '
            'novamente e sincronizar dados exigem conexão; o scanner web pode '
            'precisar baixar bibliotecas de análise. Podem ocorrer interrupções '
            'ou mudanças. Serviços externos e componentes de código aberto '
            'seguem suas próprias licenças, disponíveis em “Créditos e '
            'Licenças”.',
      ),
      LegalDocumentSection(
        'Compras e assinaturas',
        'A versão atual não oferece compras internas ou assinaturas. Se '
            'isso mudar, os preços, cancelamentos e condições serão '
            'apresentados antes da compra e estes Termos serão atualizados.',
      ),
      LegalDocumentSection(
        'Contato e mudanças',
        'Para suporte ou dúvidas sobre estes Termos, escreva para '
            '$contactEmail. Atualizações serão publicadas nesta tela com '
            'nova versão e data.',
      ),
    ],
  );

  static const cookies = LegalDocument(
    title: 'Cookies e Rastreamento',
    version: privacyVersion,
    updatedAt: updatedAt,
    sections: [
      LegalDocumentSection(
        'Armazenamento essencial',
        'A versão web pode usar armazenamento do navegador para manter sua '
            'sessão e preferências. O app também guarda preferências e dados '
            'do modo visitante no aparelho. Esses recursos são necessários '
            'para o funcionamento escolhido por você.',
      ),
      LegalDocumentSection(
        'Publicidade e analytics',
        'A cópia do app revisada não contém SDK de publicidade, cookies de '
            'anúncios ou analytics comportamental. Bibliotecas de mapa e de '
            'análise visual são carregadas de provedores externos na versão '
            'web; esses provedores podem receber informações técnicas da '
            'requisição. As imagens analisadas não são enviadas ao CDN das '
            'bibliotecas pelo fluxo de classificação do navegador.',
      ),
      LegalDocumentSection(
        'Como controlar',
        'Você pode apagar o armazenamento do navegador ou os dados locais do '
            'app. Isso pode encerrar sua sessão ou apagar dados que ainda não '
            'tenham sido sincronizados. A câmera e a localização também podem '
            'ser controladas nas permissões do aparelho ou navegador.',
      ),
      LegalDocumentSection(
        'Contato',
        'Para dúvidas sobre rastreamento ou armazenamento local, escreva '
            'para $contactEmail.',
      ),
    ],
  );

  static const refunds = LegalDocument(
    title: 'Cancelamento e Reembolso',
    version: termsVersion,
    updatedAt: updatedAt,
    sections: [
      LegalDocumentSection(
        'Situação nesta versão',
        'A versão atual do EcoScan AI não oferece compras dentro do app, '
            'assinaturas ou cobrança recorrente. Por isso, não há uma compra '
            'interna para cancelar ou reembolsar nesta versão.',
      ),
      LegalDocumentSection(
        'Compras futuras',
        'Se forem adicionadas compras ou assinaturas, esta política será '
            'atualizada e as condições, valores, forma de cancelamento e '
            'reembolso serão exibidos antes da confirmação. Compras feitas '
            'por uma loja seguem também os procedimentos dessa loja e os '
            'direitos previstos na legislação aplicável.',
      ),
      LegalDocumentSection(
        'Contato',
        'Para dúvidas, escreva para $contactEmail. Inclua o comprovante '
            'somente se houver uma compra relacionada ao EcoScan AI.',
      ),
    ],
  );

  static LegalDocument forKind(LegalDocumentKind kind) => switch (kind) {
    LegalDocumentKind.privacy => privacy,
    LegalDocumentKind.terms => terms,
    LegalDocumentKind.cookies => cookies,
    LegalDocumentKind.refunds => refunds,
  };
}
