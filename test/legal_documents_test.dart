import 'package:ecoscan_mobile/legal/legal_document_versions.dart';
import 'package:ecoscan_mobile/legal/legal_documents.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('legal documents identify the supplied controller and contact', () {
    expect(LegalDocuments.controller, 'Marcos Vinicius Araujo Silva');
    expect(LegalDocuments.contactEmail, 'mmmarcosviniciusaraujo@gmail.com');
    expect(LegalDocuments.privacy.version, LegalDocumentVersions.privacy);
    expect(LegalDocuments.terms.version, LegalDocumentVersions.terms);
  });

  test('privacy explains collection, sharing, rights and deletion', () {
    final text = LegalDocuments.privacy.sections
        .map((section) => section.body)
        .join(' ')
        .toLowerCase();
    expect(text, contains('localização'));
    expect(text, contains('supabase'));
    expect(text, contains('firebase'));
    expect(text, contains('portabilidade'));
    expect(text, contains('revogação'));
    expect(text, contains('account-deletion.html'));
  });

  test(
    'training requires separate confirmation and current app has no billing',
    () {
      final privacyText = LegalDocuments.privacy.sections
          .map((section) => section.body)
          .join(' ')
          .toLowerCase();
      final termsText = LegalDocuments.terms.sections
          .map((section) => section.body)
          .join(' ')
          .toLowerCase();
      expect(privacyText, contains('confirmação separada'));
      expect(termsText, contains('não oferece compras internas'));
      expect(LegalDocuments.refunds.sections, isNotEmpty);
      expect(LegalDocuments.cookies.sections, isNotEmpty);
    },
  );
}
