import type { Register, RenderChildren } from 'claude-code'

// Nord for Claude Code in the terminal, matching Rex (~/.config/rex/themes/Nord)
// and nord.nvim. Body text and the rest of the UI come from `/theme` →
// dark-ansi (your terminal's palette); this mod redraws what a theme can't:
// Edit/Write/Bash diffs and your own sent prompts.
//
// Change the look here. Saving reloads the mod in a running session.

// nord.nvim's palette (~/.local/share/nvim/lazy/nord.nvim/lua/nord/colors.lua)
const NORD = {
  nord0: '#2E3440', // polar_night.origin: the background
  nord1: '#3B4252', // polar_night.bright
  nord2: '#434C5E', // polar_night.brighter
  nord3: '#4C566A', // polar_night.brightest
  light: '#616E88', // polar_night.light: nord.nvim's Comment
  snow: '#D8DEE9', // snow_storm.origin: the terminal's text
  ice: '#88C0D0', // frost.ice
  water: '#81A1C1', // frost.artic_water
  red: '#BF616A', // aurora.red
  yellow: '#EBCB8B', // aurora.yellow
  green: '#A3BE8C', // aurora.green
}

const CONFIG = {
  diff: {
    // 'fg': changed lines in green/red text (like nord.nvim's errors.mode = "fg")
    // 'bg': changed lines on a tinted green/red background (nord.nvim's diff.mode = "bg")
    mode: 'fg' as 'fg' | 'bg',
    added: NORD.green,
    removed: NORD.red,
    context: NORD.light, // unchanged lines
    contextItalic: true,
    lineNumbers: NORD.nord3,
    fileName: NORD.ice,
    // 'bg' mode: how much of the added/removed color is mixed into nord0 (0..1)
    tint: 0.25,
    collapsedLines: 40, // lines shown before "ctrl+o to expand"
  },
  prompt: {
    enabled: true, // your sent prompts on a Nord block
    background: NORD.nord1, // like nvim's CursorLine
    marker: NORD.ice,
    text: NORD.snow,
  },
}

// --- drawing ---------------------------------------------------------------

type Hunk = { oldStart: number; newStart: number; lines: string[] }
type Els = { Box: any; Text: any }

function mix(color: string, base: string, amount: number) {
  const ch = (hex: string, i: number) => parseInt(hex.slice(1 + i * 2, 3 + i * 2), 16)
  const out = [0, 1, 2].map(i => Math.round(ch(base, i) + (ch(color, i) - ch(base, i)) * amount))
  return '#' + out.map(v => v.toString(16).padStart(2, '0')).join('')
}

const D = CONFIG.diff
const BG = { added: mix(D.added, NORD.nord0, D.tint), removed: mix(D.removed, NORD.nord0, D.tint) }

function drawHunks({ Box, Text }: Els, hunks: Hunk[], keyBase: string, isExpanded: boolean, budget: { left: number; hidden: number }) {
  const width = String(Math.max(...hunks.map(hunk => Math.max(hunk.oldStart, hunk.newStart) + hunk.lines.length))).length
  const pad = (n: number | '') => String(n).padStart(width, ' ')
  const rows: RenderChildren[] = []
  hunks.forEach((hunk, hi) => {
    let oldN = hunk.oldStart
    let newN = hunk.newStart
    if (hi > 0 && (isExpanded || budget.left > 0)) {
      rows.push(<Text key={`${keyBase}gap${hi}`} color={D.lineNumbers}>{pad('')}  ⋯</Text>)
    }
    hunk.lines.forEach((line, li) => {
      const sign = line[0] ?? ' '
      const body = line.slice(1)
      let num: number
      if (sign === '+') num = newN++
      else if (sign === '-') num = oldN++
      else { num = newN++; oldN++ }
      if (!isExpanded && budget.left <= 0) { budget.hidden++; return }
      budget.left--
      const kind = sign === '+' ? 'added' : sign === '-' ? 'removed' : undefined
      const accent = kind ? D[kind] : undefined
      const bg = kind && D.mode === 'bg' ? BG[kind] : undefined
      const textColor = !kind ? D.context : D.mode === 'bg' ? NORD.snow : accent
      rows.push(
        <Box key={`${keyBase}${hi}:${li}`} flexDirection="row" backgroundColor={bg}>
          <Box flexShrink={0}>
            <Text color={accent ?? D.lineNumbers} backgroundColor={bg}>{pad(num)} </Text>
          </Box>
          <Box flexShrink={0}>
            <Text color={accent} backgroundColor={bg} weight="bold">{kind ? sign : ' '} </Text>
          </Box>
          <Box flexGrow={1} flexShrink={1}>
            <Text color={textColor} backgroundColor={bg} italic={!kind && D.contextItalic}>{body}</Text>
          </Box>
        </Box>,
      )
    })
  })
  return rows
}

function counts(hunks: Hunk[]) {
  let added = 0
  let removed = 0
  for (const hunk of hunks) for (const l of hunk.lines) {
    if (l.startsWith('+')) added++
    else if (l.startsWith('-')) removed++
  }
  return { added, removed }
}

function Count({ Text }: Els, hunks: Hunk[], label?: string) {
  const { added, removed } = counts(hunks)
  return (
    <Text>
      {label ? <Text color={D.fileName}>{label} </Text> : null}
      <Text color={D.added}>+{added}</Text>
      <Text color={D.lineNumbers}> </Text>
      <Text color={D.removed}>-{removed}</Text>
    </Text>
  )
}

type BashDiff = { files: { filePath: string; hunks: Hunk[] }[]; moreFiles: number }

export const register: Register = on => {
  // Your own sent prompts: a Nord block instead of Claude Code's neutral gray
  on('ui.render', { component: 'UserMessage' }, ($, e, next) => {
    const P = CONFIG.prompt
    const { origin, from, task, text } = e.props
    if (!P.enabled || e.surface !== 'terminal' || origin.kind !== 'composer' || from || task || !text.trim()) return next(e)
    const { Box, Text } = $.ui.resolve(e)
    return (
      <Box flexDirection="row" backgroundColor={P.background} paddingRight={1}>
        <Text color={P.marker} backgroundColor={P.background} weight="bold">❯ </Text>
        <Box flexShrink={1} flexGrow={1}>
          <Text color={P.text} backgroundColor={P.background}>{text}</Text>
        </Box>
      </Box>
    )
  })

  on('ui.render', { component: 'ToolResult' }, async ($, e, next) => {
    const { tool, isErrored } = e.props
    const isExpanded = e.props.isExpanded === true
    if (e.surface !== 'terminal' || isErrored) return next(e)
    const els = $.ui.resolve(e) as Els
    const { Box, Text } = els
    const more = (n: number, what: string) => <Text color={D.lineNumbers}>… {n} {what}</Text>

    // Edit / Write: the whole result is the diff
    if (tool === 'Edit' || tool === 'Write') {
      const hunks = (e.props.output as { structuredPatch?: Hunk[] } | undefined)?.structuredPatch
      if (!hunks || hunks.length === 0) return next(e)
      const budget = { left: D.collapsedLines, hidden: 0 }
      const rows = drawHunks(els, hunks, '', isExpanded, budget)
      return (
        <Box flexDirection="column">
          {Count(els, hunks)}
          {rows}
          {budget.hidden > 0 ? more(budget.hidden, 'more lines (ctrl+o to expand)') : null}
        </Box>
      )
    }

    // Bash that changed files (sed -i, a script): keep its output, redraw the diff
    if (tool === 'Bash') {
      const out = e.props.output as ({ bashEditDiff?: BashDiff } & Record<string, unknown>) | undefined
      const diff = out?.bashEditDiff
      if (!out || !diff || !diff.files?.length) return next(e)
      const { bashEditDiff: _drop, ...rest } = out
      const engine = await next({ ...e, props: { ...e.props, output: rest } })
      const budget = { left: D.collapsedLines, hidden: 0 }
      const home = /^\/Users\/[^/]+/
      return (
        <Box flexDirection="column">
          {engine}
          {diff.files.map((f, fi) => f.hunks.length === 0 ? null : (
            <Box key={`f${fi}`} flexDirection="column">
              {Count(els, f.hunks, f.filePath.replace(home, '~'))}
              {drawHunks(els, f.hunks, `f${fi}:`, isExpanded, budget)}
            </Box>
          ))}
          {budget.hidden > 0 ? more(budget.hidden, 'more lines (ctrl+o to expand)') : null}
          {diff.moreFiles > 0 ? more(diff.moreFiles, 'more files') : null}
        </Box>
      )
    }

    return next(e)
  })
}
