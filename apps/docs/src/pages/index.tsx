import {
  BlogPreview,
  Canvas,
  Features,
  Spotlight,
  Stats,
} from '@cbnventures/docusaurus-preset-nova/blocks';

import Head from '@docusaurus/Head';
import Link from '@docusaurus/Link';
import Heading from '@theme/Heading';
import Layout from '@theme/Layout';

import styles from './index.module.css';

import type { Pages_Index_Home_Returns } from '../types/pages/index.d.ts';

/**
 * Pages - Home.
 *
 * Introduces Ivrato through its device verification model, free hardware
 * workflows, planned creation subscription, local-first Library, and recent
 * blog posts.
 *
 * @returns {Pages_Index_Home_Returns}
 *
 * @since 0.0.0
 */
function Home(): Pages_Index_Home_Returns {
  return (
    <Layout description="Ivrato is a native, local-first workspace for carefully tested third-party printers and scanners.">
      <Head>
        <title>Ivrato - One workspace for printers and scanners</title>
      </Head>
      <Canvas container="full" className={styles['hero']}>
        <div className={styles['hero-glow']} aria-hidden="true" />
        <div className={styles['hero-inner']}>
          <div className={styles['hero-copy']}>
            <p className="nova-hero-eyebrow">Native print + scan workspace</p>
            <Heading as="h1" className="nova-hero-heading">
              Your hardware deserves software that lasts.
            </Heading>
            <p className="nova-hero-tagline">
              Ivrato brings third-party printers and scanners into one local-first app. Every model earns support through physical testing, and every canvas follows the device&apos;s real limits.
            </p>
            <div className="nova-hero-actions">
              <Link className="nova-cta-primary" to="/docs/overview">
                Read the guides
              </Link>
              <Link className="nova-cta-secondary" to="/docs/devices/compatibility">
                Check device status
              </Link>
            </div>
            <div className={styles['promise-row']}>
              <span>Free image printing</span>
              <span>Free scanning</span>
              <span>Device-defined output</span>
            </div>
          </div>

          <div className={styles['studio-window']} aria-hidden="true">
            <div className={styles['studio-toolbar']}>
              <div className={styles['window-markers']}>
                <i />
                <i />
                <i />
              </div>
              <strong>Ivrato</strong>
              <span>Local Library</span>
            </div>
            <div className={styles['studio-body']}>
              <div className={styles['device-rail']}>
                <small>Added devices</small>
                <div className={`${styles['device-chip']} ${styles['device-chip-active']}`}>
                  <b>LT</b>
                  <span>
                    <strong>LetraTag</strong>
                    <small>Bluetooth</small>
                  </span>
                  <i />
                </div>
                <div className={styles['device-chip']}>
                  <b>PM</b>
                  <span>
                    <strong>PrintMaker</strong>
                    <small>Research</small>
                  </span>
                  <i />
                </div>
                <div className={styles['device-chip']}>
                  <b>Z3</b>
                  <span>
                    <strong>ePhoto Z300</strong>
                    <small>USB on Mac</small>
                  </span>
                  <i />
                </div>
              </div>
              <div className={styles['output-stage']}>
                <div className={styles['stage-heading']}>
                  <span>
                    <small>Prepared output</small>
                    <strong>Kitchen · 12 mm</strong>
                  </span>
                  <em>Free import</em>
                </div>
                <div className={styles['label-preview']}>
                  <div className={styles['label-margin']} />
                  <strong>KITCHEN · 04</strong>
                  <div className={styles['label-margin']} />
                </div>
                <div className={styles['gallery-row']}>
                  <div className={styles['gallery-photo']}>
                    <span />
                    <i />
                  </div>
                  <div className={styles['gallery-label']}>ARCHIVE</div>
                  <div className={styles['gallery-empty']} />
                </div>
                <div className={styles['stage-footer']}>
                  <span>Exact device area</span>
                  <strong>Ready to preview</strong>
                </div>
              </div>
            </div>
          </div>
        </div>
      </Canvas>

      <main>
        <section className={styles['route-section']}>
          <div className={styles['route-inner']}>
            <div className={styles['section-heading']}>
              <span>Choose a workflow</span>
              <Heading as="h2">Useful before you subscribe.</Heading>
              <p>Hardware access stays practical for everyone. The subscription pays for authoring reusable labels and print designs.</p>
            </div>
            <div className={styles['route-grid']}>
              <Link className={styles['route-card'] ?? ''} to="/docs/printing/print-an-image">
                <span className={styles['route-number']}>01</span>
                <small>Free</small>
                <strong>Import an image</strong>
                <p>Fit it to a tested printer profile, inspect the prepared pixels, and print.</p>
                <b>Open the print guide →</b>
              </Link>
              <Link className={styles['route-card'] ?? ''} to="/docs/scanning/scan-a-photo">
                <span className={styles['route-number']}>02</span>
                <small>Free</small>
                <strong>Scan and correct</strong>
                <p>Detect edges, crop, rotate, adjust tone, then keep the original scan, the reviewed crop, or both.</p>
                <b>Open the scan guide →</b>
              </Link>
              <Link className={`${styles['route-card'] ?? ''} ${styles['route-card-premium'] ?? ''}`} to="/docs/printing/design-editor">
                <span className={styles['route-number']}>03</span>
                <small>Planned subscription</small>
                <strong>Create a design</strong>
                <p>Compose reusable labels and layouts with text, system fonts, and images.</p>
                <b>See the editor →</b>
              </Link>
            </div>
          </div>
        </section>

        <Stats
          heading="A focused first release"
          description="Native Apple apps share one device model while respecting the connection paths each platform actually provides."
          surface="alt"
          items={[
            {
              value: '2',
              label: 'Native app experiences',
              color: 'primary',
            },
            {
              value: '2',
              label: 'Connection paths on Mac',
              color: 'accent',
            },
            {
              value: '1',
              label: 'Portable Library format',
              color: 'primary',
            },
            {
              value: '3',
              label: 'Initial hardware targets',
              color: 'accent',
            },
          ]}
        />

        <Features
          heading="The device defines the truth"
          items={[
            {
              icon: 'lucide:scan-search',
              title: 'Pair recognized hardware',
              description: 'Ivrato shows printers and scanners recognized by installed adapters, with identity details that help distinguish nearby units.',
            },
            {
              icon: 'lucide:ruler',
              title: 'Use real dimensions',
              description: 'Every size comes from a tested device profile. There is no custom-dimensions field that can create invalid output.',
            },
            {
              icon: 'lucide:gallery-horizontal-end',
              title: 'Preview prepared pixels',
              description: 'The final WYSIWYG preview reflects the artifact prepared by the adapter and saved with the completed print.',
            },
            {
              icon: 'lucide:images',
              title: 'Keep a visual Library',
              description: 'Browse prints and scans in one gallery, then rename, export, edit a copy, review a scan, or delete an item.',
            },
            {
              icon: 'lucide:cloud',
              title: 'Sync privately',
              description: 'Apple devices use your private iCloud database, while portable .ivrato archives give you a separate copy you control.',
            },
            {
              icon: 'lucide:blocks',
              title: 'Add devices by adapter',
              description: 'New hardware contributes its own discovery, capabilities, limits, and transport without rewriting the shared app workflow.',
            },
          ]}
        />

        <Spotlight surface="alt" heading="Support is a test result, not a guess.">
          <p className="nova-section-description">
            DYMO LetraTag 200B and the Plustek ePhoto Z300 M21U are in active verification. The handheld PrintMaker remains a research target. Their device pages publish exact revisions, measured limits, platform availability, and remaining release checks.
          </p>
          <div className="nova-section-actions">
            <Link className="nova-cta-primary" to="/docs/devices/compatibility">
              View compatibility
            </Link>
            <Link className="nova-cta-secondary" to="/docs/getting-started/free-and-subscription">
              Compare plans
            </Link>
          </div>
        </Spotlight>

        <BlogPreview
          heading="From the Blog"
          description="Release notes, development updates, and hardware testing notes."
          auto={true}
          limit={3}
        />
      </main>
    </Layout>
  );
}

export default Home;
