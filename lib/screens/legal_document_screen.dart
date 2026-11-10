import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_config.dart';
import '../legal/legal_documents.dart';

class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({required this.documentKind, super.key});

  final LegalDocumentKind documentKind;

  Future<void> _contact(BuildContext context) async {
    final opened = await launchUrl(
      Uri(
        scheme: 'mailto',
        path: LegalDocuments.contactEmail,
        queryParameters: {'subject': 'EcoScan AI — privacidade e suporte'},
      ),
    );
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir o e-mail.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final document = LegalDocuments.forKind(documentKind);
    return Scaffold(
      appBar: AppBar(title: Text(document.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          Text(
            '${document.title} · versão ${document.version}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Atualizada em ${document.updatedAt}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 18),
          for (final section in document.sections) ...[
            Text(
              section.heading,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            SelectableText(section.body),
            const SizedBox(height: 18),
          ],
          OutlinedButton.icon(
            onPressed: () => _contact(context),
            icon: const Icon(Icons.email_outlined),
            label: const Text('Falar com suporte e privacidade'),
          ),
        ],
      ),
    );
  }
}

class ThirdPartyLicensesScreen extends StatelessWidget {
  const ThirdPartyLicensesScreen({super.key});

  void _openPackageLicenses(BuildContext context) {
    showLicensePage(
      context: context,
      applicationName: AppConfig.appName,
      applicationVersion: AppConfig.appVersion,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Créditos e Licenças')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          'Bibliotecas de terceiros',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        const Text(
          'O EcoScan AI usa bibliotecas Flutter/Dart e componentes de '
          'terceiros. As licenças distribuídas com essas bibliotecas ficam '
          'disponíveis na lista de licenças do aplicativo.',
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _openPackageLicenses(context),
          icon: const Icon(Icons.menu_book_outlined),
          label: const Text('Ver licenças das bibliotecas'),
        ),
        const Divider(height: 32),
        Text(
          'Modelo de reconhecimento',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        FutureBuilder<String>(
          future: rootBundle.loadString(
            'assets/models/ULTRALYTICS_LICENSE.txt',
          ),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text(
                'O arquivo de licença do modelo não está disponível nesta compilação.',
              );
            }
            if (!snapshot.hasData) {
              return const LinearProgressIndicator();
            }
            return SelectableText(snapshot.data!);
          },
        ),
        const SizedBox(height: 18),
        const Text(
          'Os mapas usam tiles do OpenFreeMap/Esri e os dados de EcoPontos '
          'incluem informações do GeoSampa. A versão web carrega bibliotecas '
          'de TensorFlow.js e modelos relacionados do jsDelivr.',
        ),
      ],
    ),
  );
}
