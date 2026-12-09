import { expect, test } from 'claude-code/testing'

const TOOL = 'mcp__trobanga-progress__progress'
const STEP_TOOL = 'mcp__trobanga-progress__step'

type Run = { argv: readonly string[]; init?: { stdin?: string; timeoutMs?: number } }

// Stubs the session start and resolves `sent` with the first `$.process.run` the mod makes.
const setup = (on: any, answer: (run: Run) => unknown = () => ({ value: { exitCode: 0, stdout: '', stderr: '' } })) => {
  let resolve: (run: Run) => void = () => {}
  const sent = new Promise<Run>(r => (resolve = r))
  on('session.start', async (_: unknown, e: { cwd: string }) => ({ cwd: e.cwd }))
  on('tool.register', async () => ({ value: undefined }))
  on('command.register', async () => ({ value: undefined }))
  on('clock.every', async () => ({ value: undefined }))
  on('clock.now', async () => ({ value: 1000 }))
  on('session.id', async () => ({ value: 'sess-1' }))
  on('ui.open', async () => ({ value: { isPlaced: true } }))
  on('process.run', async (_: unknown, e: Run) => {
    resolve(e)
    return answer(e)
  })
  return sent
}

test('the progress tool sends its input to lgtm progress', async ($, on) => {
  const sent = setup(on)
  await $.session.start({ cwd: '/work/repo', surface: 'terminal', isInteractive: true })
  const out = await $.tool.call({ tool: TOOL, title: 'LGTM-21', phase: 'implement' })
  expect(out.result).toBe('ok: implement 4/10')

  const run = await sent
  expect(run.argv).toEqual(['lgtm', 'progress'])
  expect(run.init?.timeoutMs).toBe(3000)
  expect(JSON.parse(run.init?.stdin ?? '')).toEqual({
    kind: 'progress',
    session_id: 'sess-1',
    cwd: '/work/repo',
    input: { title: 'LGTM-21', phase: 'implement' },
  })
})

test('a step of a subagent goes to lgtm with the id and type of the agent', async ($, on) => {
  const sent = setup(on)
  on('agent.spawn', async () => ({ agentId: 'agent-7', model: 'claude-sonnet-4-5' }))
  await $.session.start({ cwd: '/work/repo', surface: 'terminal', isInteractive: true })
  await $.agent.spawn({ prompt: 'go', description: 'Write tests', subagentType: 'trobanga-skills:tdd-implementer-low', tool_use_id: 'tu-1' } as any)
  const out = await $.tool.call({ tool: STEP_TOOL, agentId: 'agent-7', done: 2, total: 5, note: 'parser' } as any)
  expect(out.result).toBe('ok')

  const run = await sent
  expect(JSON.parse(run.init?.stdin ?? '')).toEqual({
    kind: 'step',
    session_id: 'sess-1',
    cwd: '/work/repo',
    agent_id: 'agent-7',
    agent_type: 'trobanga-skills:tdd-implementer-low',
    input: { done: 2, total: 5, note: 'parser' },
  })
})

test('without session.start, for example after /clear, the cwd comes from the session', async ($, on) => {
  const sent = setup(on)
  on('session.cwd', async () => ({ value: '/work/other' }))
  await $.tool.call({ tool: STEP_TOOL, done: 1 })
  expect(JSON.parse((await sent).init?.stdin ?? '')).toEqual({ kind: 'step', session_id: 'sess-1', cwd: '/work/other', input: { done: 1 } })
})

test('a call longer than 64 KiB is not sent', async ($, on) => {
  const runs: Run[] = []
  const sent = setup(on, run => {
    runs.push(run)
    return { value: { exitCode: 0, stdout: '', stderr: '' } }
  })
  await $.session.start({ cwd: '/work/repo', surface: 'terminal', isInteractive: true })
  const big = await $.tool.call({ tool: STEP_TOOL, agentId: 'agent-7', done: 1, note: 'x'.repeat(70_000) } as any)
  expect(big).toEqual({ result: 'ok' })
  await $.tool.call({ tool: TOOL, title: 'LGTM-21' })
  await sent
  expect(runs.map(r => JSON.parse(r.init?.stdin ?? '').kind)).toEqual(['progress'])
})

test('the tool answers before lgtm ends', async ($, on) => {
  let release: () => void = () => {}
  const gate = new Promise<void>(r => (release = r))
  const sent = setup(on, async () => {
    await gate
    return { value: { exitCode: 0, stdout: '', stderr: '' } }
  })
  await $.session.start({ cwd: '/work/repo', surface: 'terminal', isInteractive: true })
  const out = await $.tool.call({ tool: TOOL, title: 'LGTM-21', phase: 'review' })
  expect(out.result).toBe('ok: review 7/10')
  await sent
  release()
})

test('a failing lgtm changes neither the answer nor the band', async ($, on) => {
  const sent = setup(on, () => ({ deny: 'lgtm: command not found' }))
  on('agent.spawn', async () => ({ agentId: 'agent-7', model: 'claude-sonnet-4-5' }))
  await $.session.start({ cwd: '/work/repo', surface: 'terminal', isInteractive: true })
  const out = await $.tool.call({ tool: TOOL, title: 'GH-12 fix parser', phase: 'review' })
  expect(out).toEqual({ result: 'ok: review 7/10' })
  await sent
  await $.agent.spawn({ prompt: 'go', description: 'Write tests', subagentType: 'trobanga-skills:tdd-implementer-low', tool_use_id: 'tu-1' } as any)
  expect(await $.tool.call({ tool: STEP_TOOL, agentId: 'agent-7', done: 1 } as any)).toEqual({ result: 'ok' })
  expect(await $.tool.call({ tool: STEP_TOOL, done: 1 })).toEqual({ result: 'ignored: only subagents report steps' })

  const ui = await $.ui.mount({
    plugin: 'trobanga-progress',
    surface: 'terminal',
    component: 'AbovePrompt',
    props: { hasSurvey: false, isCollapsed: false, isWorking: false, maxRows: 10, bodyColumns: 120, scroll: { offset: 0, bodyRows: 10 }, view: {} },
  })
  expect((await ui.findAll({ text: /GH-12 fix parser/ })).length).toBeGreaterThan(0)
  expect((await ui.findAll({ text: /review 7\/10/ })).length).toBeGreaterThan(0)
  await ui.unmount()
})
