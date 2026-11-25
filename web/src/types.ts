export type NoteType = 'knowledge' | 'finding' | 'experience' | 'lesson' | 'resource' | 'glossary'
export type Domain = 'data-engineering' | 'banking' | 'project-management' | 'english-teaching' | 'general'
export type NoteStatus = 'seed' | 'growing' | 'evergreen'
export type Confidence = 'low' | 'medium' | 'high'
export type Lang = 'vi' | 'en'

export type BuddyMood =
  | 'idle'
  | 'waving'
  | 'running'
  | 'running-left'
  | 'running-right'
  | 'thinking'
  | 'jumping'
  | 'review'
  | 'failed'
  | 'waiting'
  | 'sleeping'

export type BuddyTalkPose = 'talk' | 'think' | 'oops' | 'proud'

export interface BuddyEvent {
  mood: BuddyMood
  pose?: BuddyTalkPose
  text?: string
  ctaLabel?: string
  ctaRoute?: string
  durationMs?: number
}

export interface NoteHeading {
  level: number
  text: string
  slug: string
}

export interface ChecklistItem {
  index: number
  group: string
  checkedInFile: boolean
  text: string
}

export interface KBNote {
  path: string
  routePath: string
  title: string
  type: NoteType
  domain: Domain
  tags: string[]
  status: NoteStatus
  confidence: Confidence
  lang: Lang
  created: string
  updated: string
  sources: string[]
  relatedPaths: string[]
  backlinkPaths: string[]
  translationPath: string | null
  summary: string
  body: string
  headings: NoteHeading[]
  checklists: ChecklistItem[]
  slug: string
}

export interface QuizQuestion {
  id: string
  type: 'single_choice' | 'multi_choice' | 'true_false' | 'short_answer'
  prompt: string
  options?: Record<string, string>
  answer: string | string[]
  explanation: string
  difficulty: 'easy' | 'medium' | 'hard'
  tags: string[]
}

export interface LessonQuiz {
  lesson: string
  questions: QuizQuestion[]
}

export interface LabTask {
  index: number
  title: string
  prompt: string
}

export interface LabSolution {
  index: number
  title: string
  fullText: string
  codeOnly: string
}

export interface LabTableDoc {
  name: string
  /** What one row of the table represents. */
  description: string
  /** Column name to its meaning, from trailing comments in CREATE TABLE. */
  columns: Record<string, string>
}

export interface LessonLab {
  ext: string
  /** The lab's business context ("Bối cảnh"), empty when the exercise file has none. */
  intro?: string
  tableDocs?: LabTableDoc[]
  exercisePath: string
  solutionPath: string | null
  exerciseCode: string
  solutionCode: string
  setupSql: string
  tasks: LabTask[]
  solutions: LabSolution[]
}

export interface CourseLesson {
  id: string
  number: number
  shortTitle: string
  title: string
  notePath: string
  routePath: string
  summary: string
  tags: string[]
  updated: string
  quiz: LessonQuiz | null
  lab: LessonLab | null
}

export interface KBCourse {
  slug: string
  title: string
  description: string
  goals: string[]
  prerequisites: string[]
  estimatedHours: number
  hubNotePath: string | null
  lessons: CourseLesson[]
}

export interface RoadmapItem {
  text: string
  label: string
  notePath: string | null
  routePath: string | null
}

export interface RoadmapQuarter {
  quarter: string
  goals: RoadmapItem[]
  studying: RoadmapItem[]
  done: RoadmapItem[]
  notes: RoadmapItem[]
}

export interface GraphNode {
  id: string
  label: string
  type: NoteType
  domain: Domain
  status: NoteStatus
  confidence: Confidence
  routePath: string
  degree: number
}

export interface GraphEdge {
  source: string
  target: string
  kind: 'related' | 'inline'
}

export interface KBData {
  generatedAt: string
  notes: KBNote[]
  courses: KBCourse[]
  roadmap: RoadmapQuarter[]
  graph: {
    nodes: GraphNode[]
    edges: GraphEdge[]
  }
}

export interface QuizAttempt {
  score: number
  total: number
  timestamp: string
}

export interface BuddyPreferences {
  muted: boolean
  lockPosition: boolean
}

export interface LearningProgress {
  completedLessons: Record<string, boolean>
  solvedExercises: Record<string, boolean>
  sqlDrafts: Record<string, string>
  checkedQuestions: Record<string, boolean>
  quizHistory: Record<string, QuizAttempt[]>
  bookmarks: Record<string, boolean>
  bones: number
  streakDays: number
  lastStudyDate: string | null
  pomodoroSessions: number
  buddyPrefs: BuddyPreferences
}
