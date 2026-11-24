export const meta = {
  name: 'learn-audit-prep',
  description: 'Prepare a /learn audit: Opus question bank with a code coverage check, a Sonnet critic and at most one Opus revision, plus a Sonnet fact-check with one batch skeptic, as two parallel chains',
  whenToUse: 'Called by the /learn skill in audit mode, before the oral exam. args: {topic, subtopics[], target_level: "L2"|"L4"|"L5", key_terms[], sources[], note_paths[]}',
  phases: [
    { title: 'Question bank', detail: 'kb-examiner (Opus), coverage check in code, critic (Sonnet), at most 1 revision', model: 'opus' },
    { title: 'Fact-check', detail: 'kb-fact-checker on the notes', model: 'sonnet' },
    { title: 'Verify findings', detail: 'one skeptic checks all wrong and incomplete claims in one pass', model: 'sonnet' },
  ],
}

const a = args || {}
for (const k of ['topic', 'subtopics', 'target_level', 'note_paths']) if (!a[k] || (Array.isArray(a[k]) && !a[k].length)) throw new Error('args.' + k + ' is required')
const lv = (s) => Number(String(s).replace(/[^0-9]/g, ''))
const target = lv(a.target_level)
const top = Math.min(target + 1, 5)
const list = (xs) => (xs && xs.length ? xs.join('; ') : 'none')

const STR = { type: 'string' }
const STRS = { type: 'array', items: STR }
const LEVEL = { type: 'string', enum: ['L1', 'L2', 'L3', 'L4', 'L5'] }
const FORMATS = ['explain', 'feynman', 'scenario', 'predict', 'spot-error', 'draw', 'fill-blank', 'compare', 'design']

const BANK = {
  type: 'object',
  properties: {
    questions: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          id: STR, subtopic: STR, level: LEVEL, format: { type: 'string', enum: FORMATS }, question: STR,
          show_diagram: STR, reference_diagram: STR, key_points: STRS, red_flags: STRS, follow_ups: STRS,
          rubric: { type: 'object', properties: { 0: STR, 1: STR, 2: STR, 3: STR }, required: ['0', '1', '2', '3'] },
          source: STR,
        },
        required: ['id', 'subtopic', 'level', 'format', 'question', 'key_points', 'red_flags', 'follow_ups', 'rubric', 'source'],
      },
    },
  },
  required: ['questions'],
}

const REVIEW = {
  type: 'object',
  properties: { issues: { type: 'array', items: { type: 'object', properties: { id: STR, problem: STR, fix: STR }, required: ['id', 'problem', 'fix'] } } },
  required: ['issues'],
}

const FACTS = {
  type: 'object',
  properties: {
    counts: { type: 'object', properties: { wrong: { type: 'integer' }, incomplete: { type: 'integer' }, unsupported: { type: 'integer' }, ok: { type: 'integer' } }, required: ['wrong', 'incomplete', 'unsupported', 'ok'] },
    findings: { type: 'array', items: { type: 'object', properties: { note: STR, claim: STR, class: { type: 'string', enum: ['wrong', 'incomplete', 'unsupported'] }, why: STR, source: STR }, required: ['note', 'claim', 'class', 'why', 'source'] } },
    gaps: { type: 'array', items: { type: 'object', properties: { concept: STR, why_it_matters: STR, where_to_learn: STR }, required: ['concept', 'why_it_matters'] } },
    example_problems: STRS,
  },
  required: ['counts', 'findings', 'gaps'],
}

const VERDICTS = {
  type: 'object',
  properties: {
    verdicts: { type: 'array', items: { type: 'object', properties: { index: { type: 'integer' }, refuted: { type: 'boolean' }, reason: STR, source: STR }, required: ['index', 'refuted', 'reason'] } },
  },
  required: ['verdicts'],
}

// Deterministic coverage check: no agent needed to count. Same rules as scripts/audit_tools.py coverage(),
// which is authoritative: the main session re-runs it on the returned bank.
function coverage(bank) {
  const qs = (bank && bank.questions) || []
  const problems = []
  for (const s of a.subtopics) {
    const mine = qs.filter((q) => q.subtopic.trim().toLowerCase() === s.trim().toLowerCase())
    for (let l = 1; l <= top; l++) if (!mine.some((q) => lv(q.level) === l)) problems.push('subtopic "' + s + '" has no L' + l + ' question')
    if (target >= 3 && !mine.some((q) => q.format === 'scenario' && lv(q.level) >= 3)) problems.push('subtopic "' + s + '" has no scenario at L3 or above')
    if (target >= 5 && !mine.some((q) => q.format === 'feynman')) problems.push('subtopic "' + s + '" has no feynman question (teach level)')
  }
  const need = { draw: 2, 'spot-error': 2, 'fill-blank': 1, predict: 1, feynman: 1 }
  for (const f of Object.keys(need)) {
    const n = qs.filter((q) => q.format === f).length
    if (n < need[f]) problems.push('only ' + n + ' "' + f + '" question(s), need ' + need[f])
  }
  for (const q of qs) {
    if (q.format === 'fill-blank' && !q.show_diagram) problems.push(q.id + ': fill-blank without show_diagram')
    if ((q.format === 'draw' || q.format === 'fill-blank') && !q.reference_diagram) problems.push(q.id + ': ' + q.format + ' without reference_diagram')
    if (q.show_diagram && /:::\s*rose/.test(q.show_diagram)) problems.push(q.id + ': show_diagram marks the answer with the rose class')
  }
  const ids = qs.map((q) => q.id)
  if (new Set(ids).size !== ids.length) problems.push('duplicate question ids')
  return problems
}

const examinerBrief = [
  'Topic: ' + a.topic,
  'Subtopics in scope (use these exact names in the subtopic field): ' + a.subtopics.join(' | '),
  'Target level: L' + target + '. Write questions from L1 up to L' + top + ' for each subtopic, plus one cross-subtopic design question.',
  'Key terms: ' + list(a.key_terms),
  'Sources: ' + list(a.sources),
  'Do NOT open the learner notes or 40-courses/ lessons: ' + a.note_paths.join(', '),
].join('\n')

async function questionBankChain() {
  // Writing the exam and its answer key is the hard part: Opus. Checking it against a checklist: Sonnet.
  let bank = await agent(examinerBrief, { label: 'examiner', phase: 'Question bank', agentType: 'kb-examiner', model: 'opus', schema: BANK })
  if (!bank) return null
  const problems = coverage(bank)
  const review = await agent(
    'You review an oral-exam question bank for a knowledge audit on "' + a.topic + '" (target L' + target + '). Find questions that: are yes/no or answerable by copying a definition (except L1); are not at their stated level; leak the answer in the question or show_diagram; have key_points or a reference_diagram that are factually wrong (check the sources with WebFetch); have invalid Mermaid syntax; have a rubric that cannot separate a score of 2 from 3. Report only real problems.\n\nBank (JSON):\n' + JSON.stringify(bank, null, 1),
    { label: 'bank-critic', phase: 'Question bank', model: 'sonnet', schema: REVIEW })
  const issues = review ? review.issues : []
  let revised = false
  if (problems.length || issues.length) {
    log('Question bank: ' + problems.length + ' coverage gap(s), ' + issues.length + ' quality issue(s); one revision.')
    const fix = await agent(
      examinerBrief + '\n\nRevise this bank. Keep the good questions unchanged and keep their ids. Fix every item below.\n\nCoverage gaps:\n' + (problems.map((p) => '- ' + p).join('\n') || 'none') + '\n\nQuality issues:\n' + (issues.map((i) => '- ' + i.id + ': ' + i.problem + ' Fix: ' + i.fix).join('\n') || 'none') + '\n\nCurrent bank (JSON):\n' + JSON.stringify(bank, null, 1),
      { label: 'examiner:revision', phase: 'Question bank', agentType: 'kb-examiner', model: 'opus', schema: BANK })
    if (fix) { bank = fix; revised = true }
  }
  // Coverage is re-checked in code after the revision, at no agent cost.
  const remaining = coverage(bank)
  if (remaining.length) log('Question bank still has ' + remaining.length + ' coverage gap(s) after the revision; returned for the main session.')
  return { bank, revised, critic_issues: issues, remaining_coverage_gaps: remaining }
}

async function factCheckChain() {
  const report = await agent(
    'Topic: ' + a.topic + '\nNotes to check: ' + a.note_paths.join(', ') + '\nSources: ' + list(a.sources) + '\n\nCheck these notes as your instructions say. Quote the learner exactly in claim.',
    { label: 'fact-checker', phase: 'Fact-check', agentType: 'kb-fact-checker', model: 'sonnet', schema: FACTS })
  if (!report) return null
  const toVerify = report.findings.filter((f) => f.class !== 'unsupported')
  let checked = []
  if (toVerify.length) {
    // One skeptic reviews every wrong/incomplete finding in a single pass instead of one agent per finding.
    const res = await agent(
      'A reviewer flagged these claims in a learner\'s notes. For EACH one, try to REFUTE the reviewer: is the learner claim actually correct as written, for the context the note describes? Open the cited source and the official documentation. Set refuted=true only if the learner is right and the reviewer is wrong. Cite what you read. Return one verdict per index.\n\n' +
      toVerify.map((f, i) => '[' + i + '] (' + f.class + ') ' + f.note + '\nClaim: "' + f.claim + '"\nReviewer reason: ' + f.why + '\nReviewer source: ' + f.source).join('\n\n'),
      { label: 'skeptic', phase: 'Verify findings', model: 'sonnet', schema: VERDICTS })
    const byIndex = Object.fromEntries(((res && res.verdicts) || []).map((v) => [v.index, v]))
    checked = toVerify.map((f, i) => {
      const v = byIndex[i]
      return { ...f, status: !v ? 'unverified' : v.refuted ? 'disputed' : 'confirmed', skeptic: v || null }
    })
    const disputed = checked.filter((f) => f.status === 'disputed').length
    if (disputed) log('Fact-check: the skeptic disputes ' + disputed + ' finding(s); they are kept and marked disputed for the debrief.')
  }
  const unsupported = report.findings.filter((f) => f.class === 'unsupported').map((f) => ({ ...f, status: 'unverified' }))
  return { counts: report.counts, findings: checked.concat(unsupported), gaps: report.gaps, example_problems: report.example_problems || [] }
}

const [questions, facts] = await parallel([questionBankChain, factCheckChain])
return { questions, facts }
