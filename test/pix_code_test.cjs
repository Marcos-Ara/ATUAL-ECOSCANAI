const test = require('node:test');
const assert = require('node:assert/strict');
const Pix = require('../web/pix_code.js');

test('template Pix is a valid EMV payload', () => {
  assert.equal(Pix.isValid(Pix.TEMPLATE), true);
});

test('selected amount is embedded and CRC is recalculated', () => {
  const payload = Pix.createPixCopyPaste('R$ 12,34');
  assert.equal(Pix.getField(payload, '54'), '12.34');
  assert.equal(Pix.getField(payload, '53'), '986');
  assert.equal(Pix.isValid(payload), true);
});

test('Brazilian thousands and decimal separators are parsed', () => {
  const payload = Pix.createPixCopyPaste('1.234,56');
  assert.equal(Pix.getField(payload, '54'), '1234.56');
  assert.equal(Pix.isValid(payload), true);
});

test('zero, malformed and out of range amounts are rejected', () => {
  for (const amount of ['0', 'abc', '1,234', '1000000']) {
    assert.throws(() => Pix.createPixCopyPaste(amount));
  }
});
