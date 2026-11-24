export const meta = {
  name: 'learn-lesson',
  description: 'Author and fact-check one 40-courses/ lesson for /learn lesson: Opus kb-lesson-author drafts lesson.md, diagrams, lab and quiz.yml from checked sources; Sonnet kb-fact-checker verifies every claim, lab expected output and quiz key; Opus revises once if any wrong or incomplete issue is found',
  whenToUse: 'Called by the /learn skill in lesson mode, per subtopic in scope. args: {course_slug, course_title, lesson_number, lesson_slug, subtopic, guiding_questions[], domain, hub_note_path, confirmed_sources[], prior_lessons[]}',
  phases: [
    { title: 'Author', detail: 'kb-lesson-author drafts lesson.md, Mermaid diagrams, lab and quiz.yml', model: 'opus' },
    { title: 'Fact-check', detail: 'kb-fact-checker verifies claims, lab logic and quiz answers against sources', model: 'sonnet' },
    { title: 'Revise', detail: 'kb-lesson-author fixes any wrong or incomplete finding (at most once)', model: 'opus' },
  ],
}

const a = args || {}
for (const k of ['course_slug', 'lesson_number', 'subtopic', 'domain', 'hub_note_path', 'confirmed_sources']) {
  if (a[k] === undefined || a[k] === null || (Array.isArray(a[k]) && !a[k].length)) {
    throw new Error('args.' + k + ' is required')
  }
}

const STR = { type: 'string' }
const STRS = { type: 'array', items: STR }

const LESSON_PKG = {
  type: 'object',
  properties: {
    title: STR,
    tags: STRS,
    sources: STRS,
    runtime: STR,
    lab_ext: STR,
    diagrams: {
      type: 'array',
      items: {
        type: 'object',
        properties: { asset_path: STR, caption: STR, mermaid: STR },
        required: ['asset_path', 'caption', 'mermaid'],
      },
    },
    lesson_md: STR,
    exercise_code: STR,
    solution_code: STR,
    quiz_yml: STR,
  },
  required: ['title', 'tags', 'sources', 'runtime', 'lab_ext', 'diagrams', 'lesson_md', 'exercise_code', 'solution_code', 'quiz_yml'],
}

const FACT_REVIEW = {
  type: 'object',
  properties: {
    verdict: { type: 'string', enum: ['ok', 'revise'] },
    counts: {
      type: 'object',
      properties: { wrong: { type: 'integer' }, incomplete: { type: 'integer' }, unsupported: { type: 'integer' }, ok: { type: 'integer' } },
      required: ['wrong', 'incomplete', 'unsupported', 'ok'],
    },
    issues: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          target: { type: 'string', enum: ['lesson_md', 'exercise_code', 'solution_code', 'quiz_yml', 'diagram'] },
          severity: { type: 'string', enum: ['wrong', 'incomplete', 'unsupported', 'schema'] },
          claim_or_id: STR,
          why: STR,
          fix: STR,
          source: STR,
        },
        required: ['target', 'severity', 'claim_or_id', 'why', 'fix'],
      },
    },
  },
  required: ['verdict', 'counts', 'issues'],
}

const list = (xs) => (xs && xs.length ? xs.join('\n- ') : 'none')
const nn = String(a.lesson_number).padStart(2, '0')
const BRIEF = [
  'Course: ' + (a.course_title || a.course_slug) + ' (40-courses/' + a.course_slug + '/)',
  'Lesson: ' + nn + (a.lesson_slug ? '-' + a.lesson_slug : '') + ' — ' + a.subtopic,
  'Domain: ' + a.domain,
  'Hub note: ' + a.hub_note_path,
  'Subtopic guiding questions:\n- ' + list(a.guiding_questions),
  'Confirmed sources:\n- ' + list(a.confirmed_sources),
  'Earlier lessons & shared lab schemas:\n- ' + list(a.prior_lessons),
].join('\n\n')

phase('Author')
let pkg = await agent(
  BRIEF + '\n\nAuthor the full lesson package following your role instructions. Ensure no emoji, Vietnamese prose with English technical terms, quiz option keys a..d only, kebab-case tags (use null-handling, never bare null), and portable runnable lab code.',
  { label: 'author', phase: 'Author', agentType: 'kb-lesson-author', model: 'opus', schema: LESSON_PKG }
)
if (!pkg) throw new Error('kb-lesson-author returned nothing')

phase('Fact-check')
const review = await agent(
  BRIEF + '\n\nDraft lesson package (JSON):\n' + JSON.stringify(pkg, null, 1) + '\n\n' +
  'Check every technical claim in lesson_md, every expected output and edge case in exercise_code and solution_code, every question/option/answer/explanation in quiz_yml (including YAML 1.1 traps like bare null/yes/no/on/off), and whether all guiding questions are covered. Open the confirmed sources and official documentation with WebFetch/WebSearch. Set verdict="revise" if there is any wrong, incomplete or schema issue.',
  { label: 'fact-checker', phase: 'Fact-check', agentType: 'kb-fact-checker', model: 'sonnet', schema: FACT_REVIEW }
)

let revised = false
const blocking = (review && review.issues ? review.issues : []).filter((i) => i.severity === 'wrong' || i.severity === 'incomplete' || i.severity === 'schema')
if (review && (review.verdict === 'revise' || blocking.length > 0)) {
  phase('Revise')
  const fixList = review.issues.map((i) => '- [' + i.severity + ' in ' + i.target + '] ' + i.claim_or_id + ': ' + i.why + ' -> Fix: ' + i.fix).join('\n')
  log('Lesson fact-check found ' + blocking.length + ' issue(s) to fix; running one Opus revision.')
  const updated = await agent(
    BRIEF + '\n\nRevise this lesson package to fix every issue below while keeping everything else intact.\n\nIssues:\n' + fixList + '\n\nCurrent package (JSON):\n' + JSON.stringify(pkg, null, 1),
    { label: 'author:revision', phase: 'Revise', agentType: 'kb-lesson-author', model: 'opus', schema: LESSON_PKG }
  )
  if (updated) { pkg = updated; revised = true }
}

return { lesson: pkg, fact_check: review, revised }
