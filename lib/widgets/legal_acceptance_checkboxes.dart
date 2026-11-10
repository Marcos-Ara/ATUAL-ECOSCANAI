import 'package:flutter/material.dart';

import '../legal/legal_documents.dart';
import '../screens/legal_document_screen.dart';

class LegalAcceptanceCheckboxes extends StatelessWidget {
  const LegalAcceptanceCheckboxes({
    required this.termsAccepted,
    required this.privacyAcknowledged,
    required this.enabled,
    required this.onTermsChanged,
    required this.onPrivacyChanged,
    super.key,
  });

  final bool termsAccepted;
  final bool privacyAcknowledged;
  final bool enabled;
  final ValueChanged<bool?> onTermsChanged;
  final ValueChanged<bool?> onPrivacyChanged;

  void _open(BuildContext context, LegalDocumentKind kind) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => LegalDocumentScreen(documentKind: kind),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: termsAccepted,
        onChanged: enabled ? onTermsChanged : null,
        title: Row(
          children: [
            const Expanded(child: Text('Aceito os Termos de Uso')),
            TextButton(
              onPressed: () => _open(context, LegalDocumentKind.terms),
              child: const Text('Ler'),
            ),
          ],
        ),
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: privacyAcknowledged,
        onChanged: enabled ? onPrivacyChanged : null,
        title: Row(
          children: [
            const Expanded(child: Text('Li a Política de Privacidade')),
            TextButton(
              onPressed: () => _open(context, LegalDocumentKind.privacy),
              child: const Text('Ler'),
            ),
          ],
        ),
      ),
    ],
  );
}
