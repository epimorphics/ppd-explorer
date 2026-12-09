/**
 * ESLint config, from the shared Epimorphics front-end template:
 * https://github.com/epimorphics/front-end-templates/blob/main/eslint.config.ts
 *
 * Keep the `custom-stylistic` rules the same as the template so code looks the
 * same across projects. Settings specific to ppd-explorer are marked as such.
 */
import { defineConfig } from 'eslint/config'
import globals from 'globals'
import js from '@eslint/js'
import stylistic from '@stylistic/eslint-plugin'
import tseslint from 'typescript-eslint'
import pluginPlaywright from 'eslint-plugin-playwright'

export default defineConfig([
  // Generated and output folders
  {
    ignores: [
      '**/.yarn/**',
      '**/coverage/**',
      '**/node_modules/**',
      '**/dist/**',
      '**/playwright-report/**',
      '**/test-results/**',
      'app/assets/builds/**',
      'app/assets/javascripts/**', // ppd-explorer: legacy Sprockets JavaScript, not linted
      'app/assets/config/**', // ppd-explorer: Sprockets manifest
      'log/**',
      'public/**',
      'tmp/**',
      'vendor/**',
    ],
  },

  // Presets. Order matters: later entries override earlier ones.
  js.configs.recommended,
  ...tseslint.configs.strict,
  stylistic.configs.recommended,
  ...tseslint.configs.stylistic,

  // Globals available in every linted file
  {
    languageOptions: {
      globals: {
        ...globals.browser,
        ...globals.node,
      },
    },
  },

  // ---------------------------------------------------------------------------
  // Playwright browser tests
  // ---------------------------------------------------------------------------
  {
    ...pluginPlaywright.configs['flat/recommended'],
    files: ['test/playwright/**/*.ts'],
  },

  // ---------------------------------------------------------------------------
  // Custom TypeScript rules
  // ---------------------------------------------------------------------------
  {
    name: 'custom-ts',
    rules: {
      // Import types with `import type`, separately from values
      '@typescript-eslint/consistent-type-imports': ['error', { prefer: 'type-imports', fixStyle: 'separate-type-imports' }],
      // Unused names are errors, unless they start with _ to show they are
      // deliberately unused, e.g. a callback argument you must accept but don't need
      '@typescript-eslint/no-unused-vars': [
        'error',
        {
          args: 'all',
          argsIgnorePattern: '^_',
          caughtErrors: 'all',
          caughtErrorsIgnorePattern: '^_',
          destructuredArrayIgnorePattern: '^_',
          varsIgnorePattern: '^_',
          ignoreRestSiblings: true,
        },
      ],
    },
  },

  // ---------------------------------------------------------------------------
  // Custom stylistic rules, shared across repos: keep them the same as the template
  // ---------------------------------------------------------------------------
  {
    name: 'custom-stylistic',
    rules: {
      '@stylistic/arrow-parens': ['warn', 'always'],
      '@stylistic/brace-style': ['error', '1tbs', { allowSingleLine: true }],
      '@stylistic/comma-dangle': ['error', 'always-multiline'],
      '@stylistic/dot-location': ['warn', 'property'],
      '@stylistic/implicit-arrow-linebreak': 'warn',
      '@stylistic/indent-binary-ops': 'warn',
      '@stylistic/indent': ['error', 2],
      '@stylistic/lines-between-class-members': ['error', 'always', { exceptAfterSingleLine: true }],
      '@stylistic/max-statements-per-line': ['warn', { max: 2 }],
      '@stylistic/member-delimiter-style': [
        'error',
        {
          multiline: { delimiter: 'none', requireLast: false },
          singleline: { delimiter: 'comma', requireLast: false },
          multilineDetection: 'brackets',
        },
      ],
      '@stylistic/multiline-comment-style': 'off',
      '@stylistic/multiline-ternary': ['error', 'always-multiline'],
      // Chains of up to 3 calls may stay on one line, e.g. list.filter(f).map(g).join(',')
      '@stylistic/newline-per-chained-call': ['warn', { ignoreChainWithDepth: 3 }],
      // An arrow whose body is a ternary needs it in brackets: (a) => (a ? 1 : 2)
      '@stylistic/no-confusing-arrow': 'warn',
      '@stylistic/no-trailing-spaces': 'warn',
      '@stylistic/operator-linebreak': ['warn', 'before'],
      '@stylistic/padded-blocks': ['warn', 'never'],
      '@stylistic/quote-props': ['error', 'as-needed'],
      '@stylistic/quotes': ['error', 'single'],
      '@stylistic/semi': ['error', 'never'],
      '@stylistic/space-before-function-paren': ['error', 'always'],
      '@stylistic/spaced-comment': 'warn',
      '@stylistic/type-generic-spacing': 'warn',
    },
  },
])
