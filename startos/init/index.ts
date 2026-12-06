import { sdk } from '../sdk'
import { seedFiles } from './seedFiles'
import { setInterfaces } from '../interfaces'
import { versionGraph } from '../versions'
import { actions } from '../actions'
import { restoreInit } from '../backups'
import { dependencies } from '../dependencies'

export const init = sdk.setupInit(
  restoreInit,
  versionGraph,
  dependencies,
  seedFiles,
  setInterfaces,
  actions,
)

export const uninit = sdk.setupUninit(versionGraph)
