import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { existsSync, renameSync } from 'node:fs'
import { resolve } from 'node:path'

export function finalizeTargetBuild(jsRoot, spec) {
  const source = resolve(jsRoot, 'iroh.node')
  const destination = resolve(jsRoot, `iroh.${spec.suffix}.node`)
  assert.ok(existsSync(source), `target build did not produce ${source}`)
  assert.ok(!existsSync(destination), `refusing to replace stale target artifact ${destination}`)
  renameSync(source, destination)
  return destination
}

const LOAD_CHECK = `
const binding = require(process.argv[1])
const capabilities = binding.bindingCapabilities()
if (capabilities.connectedHomeRelayWatch !== true || capabilities.reconnectRelay !== true) {
  throw new Error('missing relay capabilities: ' + JSON.stringify(capabilities))
}
`

/**
 * Darwin artifacts have no downstream binding-test job, so the macOS builder must load the
 * release artifact before accepting it. dyld rejects layouts that the build and the metadata
 * checks accept, such as a LINKEDIT string pool that is not 8-byte aligned in a binary
 * stamped with the macOS 27 SDK. Returns whether the artifact was loaded.
 */
export function verifyDarwinArtifactLoads(artifact, spec, host = process) {
  if (!spec.package.os.includes('darwin')) return false
  assert.ok(
    host.platform === 'darwin' && spec.package.cpu.includes(host.arch),
    `darwin artifact ${artifact} must be built on a ${spec.package.cpu.join('/')} macOS host that can load it`,
  )
  const result = spawnSync(process.execPath, ['-e', LOAD_CHECK, artifact], { encoding: 'utf8' })
  assert.equal(result.status, 0, `release artifact ${artifact} does not load on this host: ${result.stderr.trim()}`)
  return true
}
