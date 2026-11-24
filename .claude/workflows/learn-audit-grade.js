export const meta = {
  name: 'learn-audit-grade',
  description: 'Grade a /learn audit: two independent Sonnet graders (one in quick mode) and an Opus adjudicator only for disputed answers; returns raw gradings for scripts/audit_tools.py finalize',
  whenToUse: 'Called by the /learn skill in audit mode, after the oral exam. args: {question_bank_path, transcript_path, target_level: "L2"|"L4"|"L5", subtopics[], mode: "full"|"quick"}',
  phases: [
    { title: 'Grade', detail: 'two kb-grader runs in parallel (one in quick mode)', model: 'sonnet' },
    { title: 'Adjudicate', detail: 'Opus kb-grader on disputed answers only', model: 'opus' },
  ],
}

const a = args || {}
for (const k of ['question_bank_path', 'transcript_path', 'target_level', 'subtopics']) if (!a[k]) throw new Error('args.' + k + ' is required')
const lv = (s) => Number(String(s).replace(/[^0-9]/g, ''))
const target = lv(a.target_level)

const STR = { type: 'string' }
const STRS = { type: 'array', items: STR }
const GRADES = {
  type: 'object',
  properties: {
    per_question: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          id: STR, subtopic: STR, level: { type: 'string', enum: ['L1', 'L2', 'L3', 'L4', 'L5'] },
          score: { type: 'integer', minimum: 0, maximum: 3 }, confidence: { type: 'integer', minimum: 1, maximum: 5 },
          evidence: STRS, hit: STRS, missed: STRS, misconception: { type: 'boolean' }, misconception_note: STR,
          calibration: { type: 'string', enum: ['ok', 'overconfident', 'underconfident'] }, note: STR,
        },
        required: ['id', 'subtopic', 'level', 'score', 'confidence', 'evidence', 'hit', 'missed', 'misconception', 'calibration'],
      },
    },
    weakest_points: { type: 'array', items: { type: 'object', properties: { subtopic: STR, point: STR }, required: ['subtopic', 'point'] } },
    next_steps: STRS,
  },
  required: ['per_question', 'weakest_points', 'next_steps'],
}

const base = 'Question bank: ' + a.question_bank_path + '\nTranscript: ' + a.transcript_path + '\nTarget level: L' + target +
  '\nSubtopics (use these exact names): ' + a.subtopics.join(' | ') +
  '\n\nRead both files and grade every question that appears in the transcript, as your instructions say. Questions that were not asked must not appear. Copy subtopic and level from the bank. Confidence is the number the learner gave before answering.'

phase('Grade')
// Rubric-driven scoring with quoted evidence: Sonnet. Quick mode: one grader, no cross-check.
const quick = a.mode === 'quick'
const [g1, g2] = await parallel([
  () => agent(base, { label: 'grader:A', phase: 'Grade', agentType: 'kb-grader', model: 'sonnet', schema: GRADES }),
  ...(quick ? [] : [() => agent(base + '\nGrade strictly from the words in the transcript. Do not give credit for what the learner probably meant.', { label: 'grader:B', phase: 'Grade', agentType: 'kb-grader', model: 'sonnet', schema: GRADES })]),
])
const graders = [g1, g2].filter(Boolean)
if (!graders.length) throw new Error('both graders failed')

const byId = (g) => Object.fromEntries(g.per_question.map((q) => [q.id, q]))
const A = byId(graders[0])
const B = graders[1] ? byId(graders[1]) : {}

// Same dispute rule as scripts/audit_tools.py disputes(): needed here to decide whether to adjudicate.
const disputed = []
if (graders.length === 2) {
  for (const id of [...new Set(Object.keys(A).concat(Object.keys(B)))]) {
    const x = A[id], y = B[id]
    if (!x || !y || Math.abs(x.score - y.score) >= 2 || Boolean(x.misconception) !== Boolean(y.misconception)) disputed.push(id)
  }
}

phase('Adjudicate')
let adjudicated = null
if (disputed.length) {
  log(disputed.length + ' disputed answer(s): ' + disputed.join(', ') + '; sending to an adjudicator.')
  adjudicated = await agent(
    base + '\n\nTwo graders disagreed on these questions: ' + disputed.join(', ') + '. Grade ONLY these questions, after reading both gradings below and the transcript. Decide independently; quote evidence.\n\nGrader A:\n' +
    JSON.stringify(disputed.map((id) => A[id] || null), null, 1) + '\n\nGrader B:\n' + JSON.stringify(disputed.map((id) => B[id] || null), null, 1),
    { label: 'adjudicator', phase: 'Adjudicate', agentType: 'kb-grader', model: 'opus', schema: GRADES })
} else if (graders.length < 2) {
  log(quick ? 'Quick mode: one grader, no cross-check.' : 'Only one grader returned; no agreement check was possible.')
}

// Merging, depth levels and confidence are computed by `python scripts/audit_tools.py finalize`,
// the single implementation shared by every tool. Save each object below to its own file and run it.
return { grades_a: graders[0], grades_b: graders[1] || null, adjudicated, disputed }
