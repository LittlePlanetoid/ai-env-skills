import type { EngineInterface, Register } from 'claude-code'

// one line per event in AI_env's live /logs folder; a missing or read-only /logs drops the line quietly
const LOG = '/logs/<name>.log'
let logged = Promise.resolve()
function log($: EngineInterface, level: 'INFO' | 'ERROR', event: string, detail = '') {
  const line = [new Date().toISOString().replace(/\.\d+Z$/, 'Z'), level, event, detail.replace(/[\r\n]/g, ' ')].filter(Boolean).join(' ')
  // queued in order, never awaited, every failure swallowed; the line is an argument, so nothing in it runs
  logged = logged.then(() => $.process.run(['sh', '-c', 'printf "%s\\n" "$1" >> "$2"', 'sh', line, LOG], { timeoutMs: 2000 })).then(() => {}, () => {})
}

/** <description> */
export const register: Register = on => {
  on('session.start', ($, e, next) => {
    log($, 'INFO', 'session.start')
    return next(e)
  })
}
