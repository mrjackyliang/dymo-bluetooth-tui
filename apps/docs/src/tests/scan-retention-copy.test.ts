import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { describe, expect, test } from 'vitest';

/**
 * Tests - Scan Retention Copy - Scan Retention Copy.
 *
 * Product and homepage copy name every retention choice so Cropped is never
 * mistaken for a promise that Ivrato preserves the original acquisition.
 *
 * @since 0.0.0
 */
describe('Scan Retention Copy', () => {
  test.each([
    [
      'VISION.md',
      join(dirname(fileURLToPath(import.meta.url)), '../../../..', 'VISION.md'),
    ],
    [
      'homepage',
      join(dirname(fileURLToPath(import.meta.url)), '../pages/index.tsx'),
    ],
  ])('%s names every scan retention choice', (_sourceName, sourcePath) => {
    expect(readFileSync(sourcePath, 'utf8')).toContain(
      'keep the original scan, the reviewed crop, or both',
    );

    return;
  });

  return;
});
