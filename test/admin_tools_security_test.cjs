const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');

const root = path.join(__dirname, '..');

test('dataset exports use anonymous filenames and omit account IDs from manifest', () => {
  const source = fs.readFileSync(
    path.join(root, 'tool/export_supabase_dataset.py'),
    'utf8',
  );
  assert.match(source, /def sample_file_stem\(index: int\)/);
  assert.match(source, /file_stem = sample_file_stem\(index\)/);
  const manifestStart = source.indexOf('manifest.append(');
  assert.notEqual(manifestStart, -1);
  const manifestBlock = source.slice(manifestStart, source.indexOf('\n        )', manifestStart));
  assert.doesNotMatch(manifestBlock, /usuario_id|id_amostra_cliente/);
  assert.match(
    fs.readFileSync(path.join(root, '.gitignore'), 'utf8'),
    /^\/work\/ecoscan-dataset\/$/m,
  );
});

test('admin scripts never accept the service-role key in command-line arguments', () => {
  for (const file of [
    'tool/export_supabase_dataset.py',
    'tool/publish_model_to_supabase.py',
  ]) {
    const source = fs.readFileSync(path.join(root, file), 'utf8');
    assert.doesNotMatch(source, /--service-role-key/);
    assert.match(source, /SUPABASE_SERVICE_ROLE_KEY/);
  }
});

test('admin scripts validate and pin the EcoScan Supabase destination', () => {
  const validator = fs.readFileSync(path.join(root, 'tool/supabase_url.py'), 'utf8');
  assert.match(validator, /kekcfxoiyufskltnzlie\.supabase\.co/);
  assert.match(validator, /parsed\.scheme\.lower\(\) != "https"/);
  assert.match(validator, /host\.lower\(\) != _PROJECT_HOST/);
  for (const file of [
    'tool/export_supabase_dataset.py',
    'tool/publish_model_to_supabase.py',
  ]) {
    const source = fs.readFileSync(path.join(root, file), 'utf8');
    assert.match(source, /validate_supabase_url\(/);
  }
});
