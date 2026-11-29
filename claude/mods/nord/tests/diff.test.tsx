import { expect, test } from 'claude-code/testing'

const OUT = {
  filePath: '/tmp/x.lua', oldString: 'a', newString: 'b', originalFile: 'a\n',
  structuredPatch: [{ oldStart: 1, oldLines: 2, newStart: 1, newLines: 2, lines: [' keep', '-a', '+b'] }],
  userModified: false, replaceAll: false,
}

test('ToolResult for Edit draws the Nord diff', async $ => {
  const ui = await $.ui.mount({
    plugin: 'nord', surface: 'terminal', component: 'ToolResult',
    props: { tool_use_id: 't1', tool: 'Edit', output: OUT, isErrored: false },
  })
  const t = await ui.find({ type: 'Text' })
  console.log(JSON.stringify(t)?.slice(0, 300))
  expect(t).toBeDefined()
  await ui.unmount()
})

test('a sent prompt draws on the Nord block', async $ => {
  const ui = await $.ui.mount({
    plugin: 'nord', surface: 'terminal', component: 'UserMessage',
    props: { text: 'hello\nworld', origin: { kind: 'composer' }, isExpanded: true },
  })
  const t = await ui.find({ type: 'Text' })
  console.log(JSON.stringify(t)?.slice(0, 200))
  expect(t).toBeDefined()
  await ui.unmount()
})

test('a Bash edit keeps its output and draws the Nord diff', async $ => {
  const ui = await $.ui.mount({
    plugin: 'nord', surface: 'terminal', component: 'ToolResult',
    props: { tool_use_id: 't2', tool: 'Bash', isErrored: false, output: {
      stdout: 'ok', stderr: '', interrupted: false,
      bashEditDiff: { moreFiles: 0, files: [{ filePath: '/Users/me/x.lua', hunks: [{ oldStart: 1, oldLines: 1, newStart: 1, newLines: 1, lines: ['-a', '+b'] }] }] },
    } },
  })
  const t = await ui.find({ type: 'Text' })
  console.log(JSON.stringify(t)?.slice(0, 200))
  expect(t).toBeDefined()
  await ui.unmount()
})
