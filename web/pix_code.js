(function (root, factory) {
  const api = factory();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (root) root.EcoScanPix = api;
})(typeof globalThis === 'undefined' ? this : globalThis, function () {
  const TEMPLATE = '00020101021126580014BR.GOV.BCB.PIX0136d0efb0bf-db69-4062-aeb2-5447451e43ad5204000053039865802BR5906MARCOS6009SAO PAULO62070503***6304FF5E';

  function readFields(payload) {
    const fields = [];
    let offset = 0;
    while (offset < payload.length) {
      if (offset + 4 > payload.length) throw new Error('Código Pix incompleto.');
      const id = payload.slice(offset, offset + 2);
      const size = Number.parseInt(payload.slice(offset + 2, offset + 4), 10);
      if (!Number.isInteger(size) || size < 0) throw new Error('Tamanho Pix inválido.');
      const start = offset + 4;
      const end = start + size;
      if (end > payload.length) throw new Error('Campo Pix incompleto.');
      fields.push({ id, value: payload.slice(start, end) });
      offset = end;
    }
    return fields;
  }

  function encodeField(id, value) {
    const text = String(value);
    if (text.length > 99) throw new Error('Campo Pix excede o limite.');
    return id + String(text.length).padStart(2, '0') + text;
  }

  function parsePixAmount(value) {
    let text = String(value ?? '').trim().replace(/R\$/gi, '').replace(/\s/g, '');
    if (text.includes(',')) {
      if (!/^\d+(?:\.\d{3})*(?:,\d{1,2})?$/.test(text)) {
        throw new Error('Digite um valor válido, por exemplo 10,00.');
      }
      text = text.replace(/\./g, '').replace(',', '.');
    } else if (!/^\d+(?:\.\d{1,2})?$/.test(text)) {
      throw new Error('Digite um valor válido, por exemplo 10,00.');
    }
    const amount = Number(text);
    if (!Number.isFinite(amount) || amount < 0.01 || amount > 999999.99) {
      throw new Error('Escolha um valor entre R$ 0,01 e R$ 999.999,99.');
    }
    return amount.toFixed(2);
  }

  function crc16(text) {
    let crc = 0xffff;
    const bytes = new TextEncoder().encode(text);
    for (const byte of bytes) {
      crc ^= byte << 8;
      for (let bit = 0; bit < 8; bit += 1) {
        crc = (crc & 0x8000) !== 0 ? (crc << 1) ^ 0x1021 : crc << 1;
        crc &= 0xffff;
      }
    }
    return crc.toString(16).toUpperCase().padStart(4, '0');
  }

  function createPixCopyPaste(amount) {
    const formattedAmount = parsePixAmount(amount);
    const fields = readFields(TEMPLATE.slice(0, -8)).filter((field) => field.id !== '54');
    const amountField = { id: '54', value: formattedAmount };
    const countryIndex = fields.findIndex((field) => field.id === '58');
    fields.splice(countryIndex < 0 ? fields.length : countryIndex, 0, amountField);
    const crcInput = fields.map((field) => encodeField(field.id, field.value)).join('') + '6304';
    return crcInput + crc16(crcInput);
  }

  function isValid(payload) {
    if (typeof payload !== 'string' || payload.length < 12) return false;
    const crcInput = payload.slice(0, -4);
    const crcField = payload.slice(-8, -4);
    if (crcField !== '6304') return false;
    try {
      readFields(payload);
      return crc16(crcInput) === payload.slice(-4).toUpperCase();
    } catch (_) {
      return false;
    }
  }

  function getField(payload, id) {
    return readFields(payload).find((field) => field.id === id)?.value;
  }

  return { TEMPLATE, readFields, parsePixAmount, crc16, createPixCopyPaste, isValid, getField };
});
