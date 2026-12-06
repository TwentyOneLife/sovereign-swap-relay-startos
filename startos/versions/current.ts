import { IMPOSSIBLE, VersionInfo } from '@start9labs/start-sdk'

export const current = VersionInfo.of({
  version: '0.1.2:6',
  releaseNotes: {
    en_US:
      'Rebuilt on the current StartOS packaging SDK (start-sdk 4.1.0, requires StartOS 0.4.2 or newer). ' +
      'The relay itself is unchanged (daemon v0.6.20) and its settings are kept. The new SDK clears the ' +
      'security advisories in the packaging toolchain and fixes a slow memory growth in health checks. ' +
      'Restarting the relay clears its in-memory event store; connected clients re-announce.',
  },
  migrations: { up: async ({ effects }) => {}, down: IMPOSSIBLE },
})
