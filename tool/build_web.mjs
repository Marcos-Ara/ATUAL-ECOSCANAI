import { spawnSync } from 'node:child_process';
import { existsSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const scriptDirectory = path.dirname(fileURLToPath(import.meta.url));
const projectRoot = process.env.PROJECT_DIR || path.resolve(scriptDirectory, '..');
const flutterRoot = process.env.FLUTTER_ROOT?.trim();
const buildArguments = [
  'build',
  'web',
  '--release',
  '--no-web-resources-cdn',
  '--dart-define-from-file=config/mobile.json',
];

let flutterCommand;
let flutterArguments;
let useShell = false;
if (flutterRoot) {
  const dartExecutable = path.join(
    flutterRoot,
    'bin',
    'cache',
    'dart-sdk',
    'bin',
    process.platform === 'win32' ? 'dart.exe' : 'dart',
  );
  const packageConfig = path.join(
    flutterRoot,
    'packages',
    'flutter_tools',
    '.dart_tool',
    'package_config.json',
  );
  const flutterSnapshot = path.join(
    flutterRoot,
    'bin',
    'cache',
    'flutter_tools.snapshot',
  );
  const missing = [dartExecutable, packageConfig, flutterSnapshot].filter(
    (file) => !existsSync(file),
  );
  if (missing.length > 0) {
    console.error(`Flutter SDK incompleto em FLUTTER_ROOT: ${missing.join(', ')}`);
    process.exit(1);
  }
  flutterCommand = dartExecutable;
  flutterArguments = [
    `--packages=${packageConfig}`,
    flutterSnapshot,
    ...buildArguments,
  ];
} else {
  flutterCommand = process.platform === 'win32' ? 'flutter.bat' : 'flutter';
  flutterArguments = buildArguments;
  useShell = process.platform === 'win32';
}

const result = spawnSync(
  flutterCommand,
  flutterArguments,
  {
    cwd: projectRoot,
    env: process.env,
    stdio: 'inherit',
    shell: useShell,
  },
);

if (result.error) {
  console.error(`Não foi possível iniciar o Flutter: ${result.error.message}`);
  process.exit(1);
}
if (result.status !== 0) {
  console.error('A compilação Web falhou; o Hosting não será publicado.');
  process.exit(result.status ?? 1);
}

const webEntry = path.join(projectRoot, 'build', 'web', 'index.html');
if (!existsSync(webEntry)) {
  console.error(`A compilação terminou sem criar ${webEntry}.`);
  process.exit(1);
}

console.log(`Versão Web pronta para o Firebase Hosting: ${webEntry}`);
