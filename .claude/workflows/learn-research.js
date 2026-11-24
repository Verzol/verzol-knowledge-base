export const meta = {
  name: 'learn-research',
  description: 'Research a new topic for /learn start: 2 Sonnet scouts (sources; concepts and pitfalls), an Opus learning-path plan, a Sonnet critic, and an Opus revision only on high-severity issues',
  whenToUse: 'Called by the /learn skill in start mode, after the intake questions. args: {topic, purpose, target_level, known, sources[], existing_notes[]}',
  phases: [
    { title: 'Scout', detail: 'sources; concepts and pitfalls (2 in parallel)', model: 'sonnet' },
    { title: 'Synthesize', detail: 'kb-researcher plans the learning path and the diagram', model: 'opus' },
    { title: 'Critique', detail: 'checklist critic; Opus revision only if needed', model: 'sonnet' },
  ],
}

const a = args || {}
if (!a.topic) throw new Error('args.topic is required')
const list = (xs) => (xs && xs.length ? xs.join('; ') : 'none')
const BRIEF = [
  'Topic: ' + a.topic,
  'Owner purpose (generic, public repo): ' + (a.purpose || 'not given'),
  'Target level: ' + (a.target_level || 'not given') + ' (concepts = L2, work = L4, teach = L5)',
  'Already knows: ' + (a.known || 'not given'),
  'Sources named by the owner: ' + list(a.sources),
  'Existing notes in the knowledge base: ' + list(a.existing_notes),
].join('\n')

const STR = { type: 'string' }
const STRS = { type: 'array', items: STR }

const SOURCES = {
  type: 'object',
  properties: {
    sources: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          title: STR, kind: STR, url: STR, checked: { type: 'boolean' },
          how_checked: STR, relevant_parts: STR, version_or_date: STR, named_by_owner: { type: 'boolean' },
        },
        required: ['title', 'kind', 'url', 'checked', 'how_checked', 'named_by_owner'],
      },
    },
  },
  required: ['sources'],
}

const MAP = {
  type: 'object',
  properties: {
    prerequisites: { type: 'array', items: { type: 'object', properties: { name: STR, status: { type: 'string', enum: ['probably known', 'gap: learn first'] }, why: STR }, required: ['name', 'status'] } },
    concepts: { type: 'array', items: { type: 'object', properties: { name: STR, load_bearing: { type: 'boolean' } }, required: ['name', 'load_bearing'] } },
    relations: { type: 'array', items: { type: 'object', properties: { from: STR, relation: STR, to: STR }, required: ['from', 'relation', 'to'] } },
    misconceptions: { type: 'array', items: { type: 'object', properties: { belief: STR, reality: STR, source: STR }, required: ['belief', 'reality', 'source'] } },
    practical_failures: { type: 'array', items: { type: 'object', properties: { what_breaks: STR, when: STR, source: STR }, required: ['what_breaks', 'source'] } },
  },
  required: ['prerequisites', 'concepts', 'relations', 'misconceptions', 'practical_failures'],
}

const PLAN = {
  type: 'object',
  properties: {
    learning_path: {
      type: 'array',
      items: {
        type: 'object',
        properties: { order: { type: 'integer' }, subtopic: STR, covers: STR, why_here: STR, source_sections: STRS, questions: STRS, hands_on: { type: 'boolean' } },
        required: ['order', 'subtopic', 'covers', 'why_here', 'questions'],
      },
    },
    key_terms: STRS,
    prerequisite_gaps: STRS,
    misconceptions: STRS,
    mermaid: STR,
    notes: STR,
  },
  required: ['learning_path', 'key_terms', 'prerequisite_gaps', 'misconceptions', 'mermaid'],
}

const CRITIQUE = {
  type: 'object',
  properties: {
    verdict: { type: 'string', enum: ['ok', 'revise'] },
    issues: { type: 'array', items: { type: 'object', properties: { severity: { type: 'string', enum: ['high', 'medium', 'low'] }, issue: STR, fix: STR }, required: ['severity', 'issue', 'fix'] } },
  },
  required: ['verdict', 'issues'],
}

phase('Scout')
const NO_EXPLAIN = 'Do not write explanations of the concepts for the learner; return structured data only.'
// Search-and-collect work: Sonnet. Planning and judgment: Opus.
const [sources, map] = await parallel([
  () => agent(
    BRIEF + '\n\nTask: build the source list. First check every source the owner named: open each URL with WebFetch, or find the book or course on its publisher or author site. Then find 2 to 4 more, preferring official documentation, then a well-known book or course from the creators, then one practical guide. Set checked=true ONLY if you opened the page or found it on the publisher or author site; describe how in how_checked. Never invent a URL, title or version. ' + NO_EXPLAIN,
    { label: 'scout:sources', phase: 'Scout', model: 'sonnet', schema: SOURCES }),
  () => agent(
    BRIEF + '\n\nTask: map what must be understood and what goes wrong. (1) List the prerequisites, marking each "probably known" (given what the owner already knows) or "gap: learn first". (2) List 8 to 15 core concepts, mark the 3 to 5 load-bearing ones, and list the relations between them (is a kind of, depends on, replaces, is configured by). (3) List 5 to 10 common misconceptions (belief versus reality) and 3 to 6 things that break in practice. Every misconception and failure needs a real source that you opened: a docs warning, a known issue, or a reputable article. Use official documentation to make sure the concepts are current. ' + NO_EXPLAIN,
    { label: 'scout:map', phase: 'Scout', model: 'sonnet', schema: MAP }),
])
if (!sources || !map) log('A scout returned nothing; the synthesis works with what is left.')

phase('Synthesize')
const scoutData = JSON.stringify({ sources, map }, null, 1)
const synthPrompt = (extra) => BRIEF + '\n\nScout results (JSON):\n' + scoutData + '\n\n' +
  'Build the learning path from the scout results. Follow your own instructions for the number of subtopics per target level, the 2 to 3 questions per subtopic (Vietnamese with English terms, no answers), and the Mermaid flowchart (amber prerequisite gaps, accent subtopics, load-bearing concepts as small nodes; accTitle and accDescr; English labels; about 15 nodes). source_sections may only cite sources with checked=true. Drop subtopics that do not serve the owner purpose, and say in notes where a subtopic overlaps an existing note.' +
  (extra ? '\n\nRevise for these critic issues:\n' + extra : '')
let plan = await agent(synthPrompt(''), { label: 'synthesize', phase: 'Synthesize', agentType: 'kb-researcher', model: 'opus', schema: PLAN })

phase('Critique')
const critiquePrompt = (p) => BRIEF + '\n\nScout results (JSON):\n' + scoutData + '\n\nProposed plan (JSON):\n' + JSON.stringify(p, null, 1) + '\n\n' +
  'You are a skeptical learning designer. Find what is wrong or missing: load-bearing concepts not covered by any subtopic; subtopics that do not serve the purpose or target level; a missing hands-on subtopic for the work and teach levels; a wrong order (something used before it is taught); questions that are yes/no or answerable by copying a definition; reliance on sources with checked=false; misconceptions the path never confronts; an invalid or overcrowded Mermaid. Verdict "revise" only for at least one high-severity issue.'
let critique = await agent(critiquePrompt(plan), { label: 'critic', phase: 'Critique', model: 'sonnet', schema: CRITIQUE })
let revised = false
if (plan && critique && critique.verdict === 'revise') {
  const issues = critique.issues.filter((i) => i.severity !== 'low').map((i) => '- [' + i.severity + '] ' + i.issue + ' Fix: ' + i.fix).join('\n')
  const second = await agent(synthPrompt(issues), { label: 'synthesize:revision', phase: 'Critique', agentType: 'kb-researcher', model: 'opus', schema: PLAN })
  if (second) { plan = second; revised = true }
  log('Plan revised once for ' + critique.issues.filter((i) => i.severity === 'high').length + ' high-severity issue(s); remaining issues are returned for the main session to judge.')
}

return { sources: sources ? sources.sources : [], map, plan, critique, revised }
