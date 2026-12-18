import { expect, test } from 'claude-code/testing'
import type { TestBody } from 'claude-code/testing'

const LINE = /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ (INFO|ERROR) \S+( \S.*)?$/

// a fake shell: keeps each line the plugin appends to its log, or fails as a missing or read-only /logs does
const setup = (on: Parameters<TestBody>[1], fail?: 'exit' | 'throw') => {
  const lines: string[] = []
  on('process.run', (_, e) => {
    if (fail === 'throw') throw new Error('EROFS')
    if (fail) return { value: { exitCode: 1, stdout: '', stderr: 'sh: /logs/<name>.log: No such file or directory' } }
    expect(e.argv.at(-1)).toBe('/logs/<name>.log')
    lines.push(e.argv.at(-2)!)
    return { value: { exitCode: 0, stdout: '', stderr: '' } }
  })
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  return lines
}

test('session start appends one line in the format, with no private text', async ($, on) => {
  const lines = setup(on)
  await $.session.start({ cwd: '/secret', surface: 'terminal', isInteractive: true })
  expect(lines.map(l => l.replace(/^\S+ /, ''))).toEqual(['INFO session.start'])
  expect(lines[0]).toMatch(LINE)
  expect(lines[0]).not.toContain('secret')
})

for (const [fail, what] of [['exit', 'missing'], ['throw', 'read-only']] as const) {
  test(`a ${what} /logs drops the line and throws nothing`, async ($, on) => {
    const lines = setup(on, fail)
    await $.session.start({ cwd: '/secret', surface: 'terminal', isInteractive: true })
    expect(lines).toEqual([])
  })
}
