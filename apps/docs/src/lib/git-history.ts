import { execFileSync } from 'node:child_process';

import type { Lib_GitHistory_HasGitHistory_Returns } from '../types/lib/git-history';

/**
 * Lib - Git History - Has Git History.
 *
 * Keeps sitemap dates enabled once the repository has history while allowing
 * the initial production build to succeed before the first commit exists.
 *
 * @returns {Lib_GitHistory_HasGitHistory_Returns}
 *
 * @since 1.0.0
 */
export const hasGitHistory = (): Lib_GitHistory_HasGitHistory_Returns => {
  try {
    execFileSync('git', [
      'rev-parse',
      '--verify',
      'HEAD',
    ], {
      stdio: 'ignore',
    });

    return true;
  } catch {
    return false;
  }
};
