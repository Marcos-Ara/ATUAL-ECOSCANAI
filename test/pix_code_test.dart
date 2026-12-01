import 'package:ecoscan_mobile/services/pix_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('valor escolhido entra no código Pix com CRC válido', () {
    final payload = PixCode.createCopyPaste('12,34');

    expect(
      payload,
      '00020101021126580014BR.GOV.BCB.PIX0136d0efb0bf-db69-4062-aeb2-5447451e43ad'
      '520400005303986540512.345802BR5906MARCOS6009SAO PAULO62070503***63045F5E',
    );
    expect(PixCode.field(payload, '54'), '12.34');
    expect(PixCode.isValid(payload), isTrue);
  });

  test('converte o formato brasileiro de milhares e decimal', () {
    final payload = PixCode.createCopyPaste('1.234,56');

    expect(PixCode.field(payload, '54'), '1234.56');
    expect(PixCode.isValid(payload), isTrue);
  });

  test('recusa valor zero, malformado e acima do limite', () {
    for (final value in ['0', 'abc', '1,234', '1000000']) {
      expect(() => PixCode.createCopyPaste(value), throwsFormatException);
    }
  });

  test('detecta payload alterado depois de calcular o CRC', () {
    final payload = PixCode.createCopyPaste('10,00');

    expect(PixCode.isValid(payload), isTrue);
    expect(
      PixCode.isValid('${payload.substring(0, 40)}X${payload.substring(41)}'),
      isFalse,
    );
  });
}
