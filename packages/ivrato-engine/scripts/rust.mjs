import { spawnSync } from 'node:child_process';
import path from 'node:path';
import process from 'node:process';

/**
 * Scripts - Rust - Slice.
 *
 * Stores this module-level value in one named location.
 * Related code reuses it instead of duplicating the definition.
 *
 * @since 1.0.0
 */
const [command, ...args] = process.argv.slice(2);
if (!command) {
  throw new Error('Pass a Rust tool followed by its arguments.');
}

/**
 * Scripts - Rust - Resolution.
 *
 * Stores this module-level value in one named location.
 * Related code reuses it instead of duplicating the definition.
 *
 * @since 1.0.0
 */
const resolution = spawnSync(
  'rustup',
  ['which', command],
  { encoding: 'utf8' },
);
if (resolution.status !== 0) {
  process.stderr.write(resolution.stderr);
  process.exit(resolution.status ?? 1);
}

/**
 * Scripts - Rust - Executable.
 *
 * Stores this module-level value in one named location.
 * Related code reuses it instead of duplicating the definition.
 *
 * @since 1.0.0
 */
const executable = resolution.stdout.trim();

/**
 * Scripts - Rust - Result.
 *
 * Stores this module-level value in one named location.
 * Related code reuses it instead of duplicating the definition.
 *
 * @since 1.0.0
 */
const result = spawnSync(executable, args, {
  env: {
    ...process.env,
    PATH: `${path.dirname(executable)}${path.delimiter}${process.env.PATH ?? ''}`,
  },
  stdio: 'inherit',
});

if (result.error) {
  throw result.error;
}

process.exit(result.status ?? 1);
