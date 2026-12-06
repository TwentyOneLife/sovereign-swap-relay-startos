import { sdk } from './sdk'

// No chain dependency: the relay forwards opaque bytes and never reads a chain.
export const dependencies = sdk.Dependencies.of()
