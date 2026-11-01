import { NovaIdentity } from '@cbnventures/nova/toolkit';

import { hasGitHistory } from './src/lib/git-history';

import type { DocusaurusNovaConfig } from '@cbnventures/docusaurus-preset-nova/types/config';

/**
 * Docusaurus - Identity.
 *
 * Reads the documentation identity from the generated Nova configuration.
 * Fallbacks keep the site runnable while consumers finish project metadata.
 *
 * @since 0.0.0
 */
const identity = new NovaIdentity().forDocs();

/**
 * Docusaurus - Config.
 *
 * Configures the Ivrato documentation site with Nova's selected preset.
 * Consumers can extend these values through normal Docusaurus configuration.
 *
 * @since 0.0.0
 */
const config: DocusaurusNovaConfig = {
  title: identity['title'] ?? 'Documentation',
  titleDelimiter: '-',
  tagline: identity['tagline'] ?? 'Documentation',
  url: identity['url'] ?? 'https://example.com',
  baseUrl: '/',
  favicon: './favicon.ico',
  organizationName: identity['organizationName'] ?? 'your-org',
  projectName: identity['projectName'] ?? 'ivrato',
  trailingSlash: true,
  noIndex: false,
  onBrokenLinks: 'throw',
  stylesheets: ['/css/ivrato.css'],

  headTags: [
    {
      tagName: 'link',
      attributes: {
        rel: 'apple-touch-icon',
        sizes: '180x180',
        href: `${identity['baseUrl'] ?? '/'}apple-touch-icon.png`,
      },
    },
    {
      tagName: 'link',
      attributes: {
        rel: 'icon',
        type: 'image/png',
        sizes: '96x96',
        href: `${identity['baseUrl'] ?? '/'}favicon-96x96.png`,
      },
    },
    {
      tagName: 'link',
      attributes: {
        rel: 'icon',
        type: 'image/svg+xml',
        href: `${identity['baseUrl'] ?? '/'}favicon.svg`,
      },
    },
    {
      tagName: 'link',
      attributes: {
        rel: 'manifest',
        href: `${identity['baseUrl'] ?? '/'}site.webmanifest`,
      },
    },
  ],

  markdown: {
    hooks: {
      onBrokenMarkdownLinks: 'warn',
      onBrokenMarkdownImages: 'throw',
    },
  },

  i18n: {
    defaultLocale: 'en',
    locales: ['en'],
  },

  presets: [[
    '@cbnventures/docusaurus-preset-nova',
    {
      preset: 'lantern',
      overrides: {
        colors: {
          primary: {
            light: '#B4432E',
            dark: '#FF9A7A',
          },
          secondary: {
            light: '#8A5B16',
            dark: '#F1C060',
          },
          text: undefined,
          border: undefined,
          warning: undefined,
          danger: undefined,
        },
        fonts: {
          display: undefined,
          body: undefined,
          code: undefined,
        },
        navbar: undefined,
        footer: undefined,
      },
      plugins: {
        blog: {
          showReadingTime: true,
          blogTitle: 'Blog',
          blogDescription: 'Release notes, development updates, and notes on testing printers and scanners on real hardware.',
          postsPerPage: 10,
          blogSidebarTitle: 'Recent Posts',
          blogSidebarCount: 15,
          feedOptions: {
            type: [
              'rss',
              'atom',
            ],
            copyright: identity['copyright'],
            limit: 20,
            title: 'Ivrato Blog',
            description: 'Release notes, development updates, and notes on testing printers and scanners on real hardware.',
          },
        },
        docs: {
          sidebarPath: './sidebars.ts',
          routeBasePath: 'docs',
        },
        pages: undefined,
        sitemap: {
          changefreq: 'weekly',
          filename: 'sitemap.xml',
          ignorePatterns: ['/docs/tags/**'],
          lastmod: (hasGitHistory() === true) ? 'date' : null,
          priority: 0.5,
        },
      },
      search: {
        docsRouteBasePath: 'docs',
        fuzzyMatchingDistance: 1,
        hashed: true,
        highlightSearchTermsOnTargetPage: true,
        ignorePatterns: [],
        indexBlog: true,
        indexDocs: true,
        indexPages: true,
        language: ['en'],
        searchBarShortcutKeymap: 'mod+k',
        searchResultLimits: 8,
      },
      progressBar: true,
    },
  ]],

  themeConfig: {
    site: {
      logo: {
        alt: 'Ivrato',
        src: {
          light: '/images/navbar.svg',
          dark: undefined,
        },
        href: '/',
      },
      image: '/thumbnails/brand.png',
      metadata: [
        {
          name: 'description',
          content: identity['metaDescription'] ?? 'A local-first workspace for printers and scanners.',
        },
        {
          name: 'twitter:card',
          content: 'summary_large_image',
        },
      ],
    },
    colorMode: {
      defaultMode: 'system',
      disableSwitch: false,
    },
    navbar: {
      title: 'Ivrato',
      hideOnScroll: false,
      items: [
        {
          label: 'Home',
          position: 'left',
          to: '/',
          icon: 'lucide:house',
        },
        {
          label: 'Guides',
          position: 'left',
          type: 'docSidebar',
          sidebarId: 'docs',
          icon: 'lucide:book-open',
        },
        {
          label: 'Devices',
          position: 'left',
          to: '/docs/devices/compatibility',
          icon: 'lucide:printer',
        },
        {
          label: 'Plans',
          position: 'left',
          to: '/docs/getting-started/free-and-subscription',
          icon: 'lucide:badge-dollar-sign',
        },
        {
          label: 'Blog',
          position: 'left',
          to: '/blog/',
          icon: 'lucide:pen-line',
        },
        {
          label: 'GitHub',
          position: 'right',
          href: 'https://github.com/cbnventures/ivrato',
          icon: 'ri:github-fill',
        },
      ],
    },
    docs: {
      sidebar: {
        autoCollapseCategories: false,
        hideable: true,
      },
    },
    blog: {
      sidebar: {
        groupByYear: true,
      },
      layout: {
        heading: 'Blog',
        description: 'Release notes and development updates',
      },
      share: {
        platforms: [
          'linkedin',
          'reddit',
          'facebook',
          'x',
          'copy',
        ],
      },
    },
    backToTopButton: true,
    errorPages: {
      notFound: {
        title: 'This page was not found.',
        description: 'The link may be out of date, or the page may have moved. The overview links to every guide.',
        backHomeLabel: 'Go to the overview',
        backHomeHref: '/docs/overview/',
      },
      errorPageContent: {
        title: 'This page could not be loaded.',
        retryLabel: 'Try again',
      },
      error: {
        retryLabel: 'Try again',
      },
    },
    footer: {
      sections: {
        product: [
          {
            label: 'Getting started',
            href: '/docs/getting-started/first-steps',
          },
          {
            label: 'Print an image',
            href: '/docs/printing/print-an-image',
          },
          {
            label: 'Scan and edit',
            href: '/docs/scanning/scan-a-photo',
          },
          {
            label: 'Free and subscription',
            href: '/docs/getting-started/free-and-subscription',
          },
        ],
        project: [
          {
            label: 'Device compatibility',
            href: '/docs/devices/compatibility',
          },
          {
            label: 'Blog',
            href: '/blog/',
          },
          {
            label: 'Source code',
            href: 'https://github.com/cbnventures/ivrato',
          },
          {
            label: 'Report an issue',
            href: 'https://github.com/cbnventures/ivrato/issues',
          },
          {
            label: 'CBN Ventures',
            href: 'https://www.cbnventures.io/',
          },
        ],
        legal: [
          {
            label: 'Terms of Use',
            href: '/terms-of-use/',
          },
          {
            label: 'Privacy Policy',
            href: '/privacy-policy/',
          },
        ],
      },
      layout: {
        product: {
          title: 'Ivrato',
          section: 'product',
        },
        project: {
          title: 'Project',
          section: 'project',
        },
        legal: {
          title: 'Legal',
          section: 'legal',
        },
      },
      socialLinks: [{
        icon: 'ri:github-fill',
        href: 'https://github.com/cbnventures/ivrato',
        label: 'GitHub',
      }],
      copyright: identity['copyright'],
      credit: true,
      cta: {
        label: 'Check device compatibility',
        href: '/docs/devices/compatibility',
      },
    },
  },
};

export default config;
