import 'dart:convert';

class PixCode {
  PixCode._();

  static const template =
      '00020101021126580014BR.GOV.BCB.PIX0136d0efb0bf-db69-4062-aeb2-5447451e43ad'
      '5204000053039865802BR5906MARCOS6009SAO PAULO62070503***6304FF5E';

  static String normalizeAmount(String value) {
    var text = value
        .trim()
        .replaceAll(RegExp(r'R\$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s'), '');

    if (text.contains(',')) {
      if (!RegExp(r'^\d+(?:\.\d{3})*(?:,\d{1,2})?$').hasMatch(text)) {
        throw const FormatException(
          'Digite um valor válido, por exemplo 10,00.',
        );
      }
      text = text.replaceAll('.', '').replaceFirst(',', '.');
    } else if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(text)) {
      throw const FormatException('Digite um valor válido, por exemplo 10,00.');
    }

    final amount = double.tryParse(text);
    if (amount == null ||
        !amount.isFinite ||
        amount < 0.01 ||
        amount > 999999.99) {
      throw const FormatException(
        'Escolha um valor entre R\$ 0,01 e R\$ 999.999,99.',
      );
    }
    return amount.toStringAsFixed(2);
  }

  static String createCopyPaste(String amount) {
    final formattedAmount = normalizeAmount(amount);
    final fields = _readFields(
      template.substring(0, template.length - 8),
    ).where((field) => field.$1 != '54').toList();
    final countryIndex = fields.indexWhere((field) => field.$1 == '58');
    fields.insert(countryIndex < 0 ? fields.length : countryIndex, (
      '54',
      formattedAmount,
    ));
    final crcInput =
        fields.map((field) => _encodeField(field.$1, field.$2)).join() + '6304';
    return '$crcInput${_crc16(crcInput)}';
  }

  static bool isValid(String payload) {
    if (payload.length < 12 ||
        payload.substring(payload.length - 8, payload.length - 4) != '6304') {
      return false;
    }
    try {
      _readFields(payload);
      return _crc16(payload.substring(0, payload.length - 4)) ==
          payload.substring(payload.length - 4).toUpperCase();
    } on FormatException {
      return false;
    }
  }

  static String? field(String payload, String id) {
    for (final field in _readFields(payload)) {
      if (field.$1 == id) return field.$2;
    }
    return null;
  }

  static List<(String, String)> _readFields(String payload) {
    final fields = <(String, String)>[];
    var offset = 0;
    while (offset < payload.length) {
      if (offset + 4 > payload.length) {
        throw const FormatException('Código Pix incompleto.');
      }
      final id = payload.substring(offset, offset + 2);
      final size = int.tryParse(payload.substring(offset + 2, offset + 4));
      if (size == null || size < 0) {
        throw const FormatException('Tamanho Pix inválido.');
      }
      final start = offset + 4;
      final end = start + size;
      if (end > payload.length) {
        throw const FormatException('Campo Pix incompleto.');
      }
      fields.add((id, payload.substring(start, end)));
      offset = end;
    }
    return fields;
  }

  static String _encodeField(String id, String value) {
    if (value.length > 99)
      throw const FormatException('Campo Pix excede o limite.');
    return '$id${value.length.toString().padLeft(2, '0')}$value';
  }

  static String _crc16(String text) {
    var crc = 0xffff;
    for (final byte in utf8.encode(text)) {
      crc ^= byte << 8;
      for (var bit = 0; bit < 8; bit++) {
        crc = (crc & 0x8000) != 0 ? (crc << 1) ^ 0x1021 : crc << 1;
        crc &= 0xffff;
      }
    }
    return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
  }
}
