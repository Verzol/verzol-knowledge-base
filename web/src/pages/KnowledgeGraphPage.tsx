import React, { useEffect, useMemo, useRef, useState } from 'react'
import { Link } from 'react-router-dom'
import { ArrowRight, RotateCcw, ZoomIn, ZoomOut } from 'lucide-react'
import { useApp } from '../context/AppContext'
import type { Domain, GraphNode, NoteType } from '../types'
import { DomainBadge, StatusBadge, TypeBadge } from '../components/Badges'
import { VerzolGraphPawIcon, VerzolSearchIcon } from '../components/VerzolIcons'
import { Select } from '../components/ui/Select'
import { DOMAINS, NOTE_TYPES, countBy } from '../lib/taxonomy'

interface SimNode extends GraphNode {
  x: number
  y: number
  vx: number
  vy: number
}

const TYPE_COLORS: Record<NoteType, string> = Object.fromEntries(
  NOTE_TYPES.map((t) => [t.id, t.color])
) as Record<NoteType, string>

const LABEL_MAX = 24
const shortLabel = (label: string) => (label.length > LABEL_MAX ? `${label.slice(0, LABEL_MAX - 1)}…` : label)
const nodeRadius = (degree: number) => Math.min(20, 9 + degree * 1.5)

/**
 * After the force layout, push apart nodes whose circle + label boxes overlap,
 * so labels such as "SQL for analytics" and "Ghi sổ kép" stop printing on top of each other.
 */
function resolveLabelOverlaps(nodes: SimNode[]) {
  const box = (n: SimNode) => {
    const r = nodeRadius(n.degree)
    const half = Math.max(r, (shortLabel(n.label).length * 6.4) / 2) + 4
    return { x1: n.x - half, x2: n.x + half, y1: n.y - r - 2, y2: n.y + r + 20 }
  }
  for (let iter = 0; iter < 120; iter++) {
    let moved = false
    for (let i = 0; i < nodes.length; i++) {
      for (let j = i + 1; j < nodes.length; j++) {
        const a = nodes[i]
        const b = nodes[j]
        const A = box(a)
        const B = box(b)
        const ox = Math.min(A.x2, B.x2) - Math.max(A.x1, B.x1)
        const oy = Math.min(A.y2, B.y2) - Math.max(A.y1, B.y1)
        if (ox <= 0 || oy <= 0) continue
        moved = true
        // Separate along the axis that needs the smaller push.
        if (oy < ox) {
          const d = (oy / 2 + 1) * (a.y <= b.y ? -1 : 1)
          a.y += d
          b.y -= d
        } else {
          const d = (ox / 2 + 1) * (a.x <= b.x ? -1 : 1)
          a.x += d
          b.x -= d
        }
      }
    }
    if (!moved) break
  }
}

export function KnowledgeGraphPage() {
  const { data, notesByPath } = useApp()
  const [domainFilter, setDomainFilter] = useState<Domain | 'all'>('all')
  const [typeFilter, setTypeFilter] = useState<NoteType | 'all'>('all')
  const [search, setSearch] = useState('')
  const [selectedId, setSelectedId] = useState<string | null>(null)
  const [hoveredId, setHoveredId] = useState<string | null>(null)

  const [zoom, setZoom] = useState(1)
  const [pan, setPan] = useState({ x: 0, y: 0 })
  const [simNodes, setSimNodes] = useState<SimNode[]>([])

  const svgRef = useRef<SVGSVGElement | null>(null)
  const dragNodeRef = useRef<string | null>(null)
  const panningRef = useRef<{ active: boolean; startX: number; startY: number; origX: number; origY: number }>({
    active: false,
    startX: 0,
    startY: 0,
    origX: 0,
    origY: 0,
  })

  const graphDomainCounts = useMemo(() => countBy(data?.graph.nodes ?? [], (n) => n.domain), [data])
  const graphTypeCounts = useMemo(() => countBy(data?.graph.nodes ?? [], (n) => n.type), [data])

  const filteredGraph = useMemo(() => {
    if (!data) return { nodes: [], edges: [] }
    const q = search.trim().toLowerCase()
    const nodes = data.graph.nodes.filter((n) => {
      if (domainFilter !== 'all' && n.domain !== domainFilter) return false
      if (typeFilter !== 'all' && n.type !== typeFilter) return false
      if (q && !n.label.toLowerCase().includes(q)) return false
      return true
    })
    const valid = new Set(nodes.map((n) => n.id))
    const edges = data.graph.edges.filter((e) => valid.has(e.source) && valid.has(e.target))
    return { nodes, edges }
  }, [data, domainFilter, typeFilter, search])

  useEffect(() => {
    const cx = 480
    const cy = 320
    const count = filteredGraph.nodes.length
    const initial: SimNode[] = filteredGraph.nodes.map((n, idx) => {
      const angle = (2 * Math.PI * idx) / Math.max(1, count)
      const radius = count <= 1 ? 0 : 190
      return {
        ...n,
        x: cx + Math.cos(angle) * radius,
        y: cy + Math.sin(angle) * radius,
        vx: 0,
        vy: 0,
      }
    })

    const byId = new Map(initial.map((n) => [n.id, n]))

    for (let iter = 0; iter < 150; iter++) {
      for (let i = 0; i < initial.length; i++) {
        for (let j = i + 1; j < initial.length; j++) {
          const a = initial[i]
          const b = initial[j]
          let dx = b.x - a.x
          let dy = b.y - a.y
          const distSq = dx * dx + dy * dy + 1
          const dist = Math.sqrt(distSq)
          const force = 26000 / distSq
          dx = (dx / dist) * force
          dy = (dy / dist) * force
          a.vx -= dx
          a.vy -= dy
          b.vx += dx
          b.vy += dy
        }
      }

      for (const e of filteredGraph.edges) {
        const s = byId.get(e.source)
        const t = byId.get(e.target)
        if (!s || !t) continue
        const dx = t.x - s.x
        const dy = t.y - s.y
        const dist = Math.sqrt(dx * dx + dy * dy) || 1
        const targetLen = 200
        const k = 0.04 * (dist - targetLen)
        const fx = (dx / dist) * k
        const fy = (dy / dist) * k
        s.vx += fx
        s.vy += fy
        t.vx -= fx
        t.vy -= fy
      }

      for (const n of initial) {
        n.vx += (cx - n.x) * 0.012
        n.vy += (cy - n.y) * 0.012
        n.vx *= 0.78
        n.vy *= 0.78
        n.x += n.vx
        n.y += n.vy
      }
    }

    resolveLabelOverlaps(initial)
    setSimNodes(initial)
  }, [filteredGraph])

  const neighborMap = useMemo(() => {
    const map: Record<string, Set<string>> = {}
    for (const n of filteredGraph.nodes) map[n.id] = new Set([n.id])
    for (const e of filteredGraph.edges) {
      map[e.source]?.add(e.target)
      map[e.target]?.add(e.source)
    }
    return map
  }, [filteredGraph])

  const activeFocusId = hoveredId || selectedId
  const activeSet = activeFocusId ? neighborMap[activeFocusId] : null
  const selectedNote = selectedId ? notesByPath[selectedId] : null
  const nodePosMap = useMemo(() => new Map(simNodes.map((n) => [n.id, n])), [simNodes])

  const toGraphCoords = (clientX: number, clientY: number) => {
    if (!svgRef.current) return { x: 0, y: 0 }
    const rect = svgRef.current.getBoundingClientRect()
    return {
      x: (clientX - rect.left - pan.x) / zoom,
      y: (clientY - rect.top - pan.y) / zoom,
    }
  }

  return (
    <div className="h-full flex flex-col lg:flex-row overflow-hidden">
      {/* Main Graph Canvas Area */}
      <div className="flex-1 flex flex-col min-w-0 h-full relative bg-[var(--bg-app)]">
        <div className="px-5 py-3.5 flex items-center justify-between gap-3 flex-wrap border-b border-[var(--border-subtle)] bg-[var(--bg-surface)] z-10">
          <div className="flex items-center gap-3 flex-wrap">
            <VerzolGraphPawIcon className="w-6 h-6" />
            <h1 className="text-base font-extrabold m-0">Bản đồ tri thức</h1>
            <span className="px-2.5 py-0.5 rounded-full text-xs font-bold bg-[var(--bg-subtle)] text-[var(--text-muted)]">
              {simNodes.length} nút · {filteredGraph.edges.length} nối
            </span>

            <div className="relative">
              <VerzolSearchIcon className="w-4.5 h-4.5 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
              <input
                type="text"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder="Tìm nút..."
                className="pl-9 pr-3 py-1.5 rounded-xl border-2 border-[var(--border-subtle)] bg-[var(--bg-subtle)] text-sm w-44 focus:outline-none focus:border-[var(--vk-cobalt)]"
              />
            </div>

            <Select
              size="sm"
              ariaLabel="Lọc theo mảng"
              value={domainFilter}
              onChange={(v) => setDomainFilter(v as Domain | 'all')}
              className="min-w-[170px]"
              options={[
                { value: 'all', label: 'Tất cả mảng', count: data?.graph.nodes.length ?? 0 },
                ...DOMAINS.filter((d) => graphDomainCounts[d.id]).map((d) => ({
                  value: d.id as string,
                  label: d.label,
                  dot: d.color,
                  count: graphDomainCounts[d.id],
                })),
              ]}
            />

            <Select
              size="sm"
              ariaLabel="Lọc theo loại"
              value={typeFilter}
              onChange={(v) => setTypeFilter(v as NoteType | 'all')}
              className="min-w-[160px]"
              options={[
                { value: 'all', label: 'Mọi loại', count: data?.graph.nodes.length ?? 0 },
                ...NOTE_TYPES.filter((t) => graphTypeCounts[t.id]).map((t) => ({
                  value: t.id as string,
                  label: t.label,
                  dot: t.color,
                  count: graphTypeCounts[t.id],
                })),
              ]}
            />
          </div>

          <div className="flex items-center gap-1.5">
            <button
              type="button"
              onClick={() => setZoom((z) => Math.min(2.4, z + 0.2))}
              className="p-2 rounded-xl border-2 border-[var(--border-subtle)] bg-[var(--bg-surface)] hover:bg-[var(--bg-subtle)] cursor-pointer"
              title="Phóng to"
            >
              <ZoomIn className="w-4 h-4" />
            </button>
            <button
              type="button"
              onClick={() => setZoom((z) => Math.max(0.45, z - 0.2))}
              className="p-2 rounded-xl border-2 border-[var(--border-subtle)] bg-[var(--bg-surface)] hover:bg-[var(--bg-subtle)] cursor-pointer"
              title="Thu nhỏ"
            >
              <ZoomOut className="w-4 h-4" />
            </button>
            <button
              type="button"
              onClick={() => {
                setZoom(1)
                setPan({ x: 0, y: 0 })
                setSelectedId(null)
              }}
              className="p-2 rounded-xl border-2 border-[var(--border-subtle)] bg-[var(--bg-surface)] hover:bg-[var(--bg-subtle)] cursor-pointer"
              title="Đặt lại góc nhìn"
            >
              <RotateCcw className="w-4 h-4" />
            </button>
          </div>
        </div>

        <svg
          ref={svgRef}
          onWheel={(e) => {
            e.preventDefault()
            const delta = e.deltaY < 0 ? 0.1 : -0.1
            setZoom((z) => Math.min(2.5, Math.max(0.4, z + delta)))
          }}
          onMouseDown={(e) => {
            if (e.target === svgRef.current) {
              panningRef.current = {
                active: true,
                startX: e.clientX,
                startY: e.clientY,
                origX: pan.x,
                origY: pan.y,
              }
            }
          }}
          onMouseMove={(e) => {
            if (dragNodeRef.current) {
              const pt = toGraphCoords(e.clientX, e.clientY)
              setSimNodes((prev) =>
                prev.map((n) => (n.id === dragNodeRef.current ? { ...n, x: pt.x, y: pt.y } : n))
              )
            } else if (panningRef.current.active) {
              setPan({
                x: panningRef.current.origX + (e.clientX - panningRef.current.startX),
                y: panningRef.current.origY + (e.clientY - panningRef.current.startY),
              })
            }
          }}
          onMouseUp={() => {
            dragNodeRef.current = null
            panningRef.current.active = false
          }}
          className="flex-1 w-full h-full cursor-grab active:cursor-grabbing select-none"
        >
          <g transform={`translate(${pan.x}, ${pan.y}) scale(${zoom})`}>
            {filteredGraph.edges.map((e, i) => {
              const s = nodePosMap.get(e.source)
              const t = nodePosMap.get(e.target)
              if (!s || !t) return null
              const highlighted =
                activeFocusId && (e.source === activeFocusId || e.target === activeFocusId)
              const dimmed = activeSet && !(activeSet.has(e.source) && activeSet.has(e.target))
              return (
                <line
                  key={i}
                  x1={s.x}
                  y1={s.y}
                  x2={t.x}
                  y2={t.y}
                  stroke={highlighted ? '#3b82f6' : '#94a3b8'}
                  strokeWidth={highlighted ? 2.4 : 1.3}
                  strokeOpacity={dimmed ? 0.14 : highlighted ? 0.9 : 0.42}
                  strokeDasharray={e.kind === 'inline' ? '4 3' : undefined}
                />
              )
            })}

            {simNodes.map((n) => {
              const r = nodeRadius(n.degree)
              const color = TYPE_COLORS[n.type] || '#1e4db7'
              const dimmed = activeSet && !activeSet.has(n.id)
              const isSelected = selectedId === n.id
              return (
                <g
                  key={n.id}
                  transform={`translate(${n.x}, ${n.y})`}
                  style={{ opacity: dimmed ? 0.22 : 1, transition: 'opacity 150ms' }}
                  onMouseEnter={() => setHoveredId(n.id)}
                  onMouseLeave={() => setHoveredId(null)}
                  onMouseDown={(e) => {
                    e.stopPropagation()
                    dragNodeRef.current = n.id
                    setSelectedId(n.id)
                  }}
                  className="cursor-pointer"
                >
                  {isSelected && (
                    <circle r={r + 5} fill="none" stroke="#3b82f6" strokeWidth={2.5} strokeOpacity={0.75} />
                  )}
                  <circle r={r} fill={color} stroke="#ffffff" strokeWidth={2} />
                  <title>{n.label}</title>
                  <text
                    y={r + 15}
                    textAnchor="middle"
                    className="vk-graph-label fill-slate-700 dark:fill-slate-200 text-xs font-semibold pointer-events-none"
                  >
                    {shortLabel(n.label)}
                  </text>
                </g>
              )
            })}
          </g>
        </svg>

        <div className="absolute bottom-4 left-4 px-4 py-2 rounded-xl border-2 border-[var(--border-subtle)] bg-[var(--bg-surface)]/95 backdrop-blur-xs flex items-center gap-3.5 flex-wrap text-xs font-semibold">
          {NOTE_TYPES.filter((t) => graphTypeCounts[t.id]).map((t) => (
            <span key={t.id} className="inline-flex items-center gap-1.5 text-[var(--text-secondary)]">
              <span className="w-3 h-3 rounded-full" style={{ backgroundColor: t.color }} />
              {t.label}
            </span>
          ))}
        </div>
      </div>

      {/* Right Node Inspector */}
      <aside className="w-full lg:w-84 shrink-0 border-t lg:border-t-0 lg:border-l border-[var(--border-subtle)] bg-[var(--bg-surface)] p-6 overflow-y-auto">
        {selectedNote ? (
          <div className="space-y-4">
            <div className="flex items-center justify-between gap-2">
              <TypeBadge type={selectedNote.type} />
              <StatusBadge status={selectedNote.status} />
            </div>

            <div>
              <h2 className="text-lg font-extrabold m-0 leading-snug">
                {selectedNote.title}
              </h2>
              <div className="mt-2">
                <DomainBadge domain={selectedNote.domain} />
              </div>
            </div>

            {selectedNote.summary && (
              <p className="text-sm text-[var(--text-secondary)] leading-relaxed m-0">
                {selectedNote.summary}
              </p>
            )}

            <Link
              to={selectedNote.routePath}
              className="w-full py-2.5 px-4 rounded-xl text-sm vk-btn-primary flex items-center justify-center gap-2"
            >
              <span>{selectedNote.type === 'lesson' ? 'Vào bài học' : 'Mở ghi chú'}</span>
              <ArrowRight className="w-4 h-4" />
            </Link>

            <div className="pt-4 border-t border-[var(--border-subtle)] space-y-2">
              <div className="text-xs font-extrabold uppercase tracking-wider text-[var(--text-muted)]">
                Liên kết ({selectedNote.relatedPaths.length + selectedNote.backlinkPaths.length})
              </div>
              <div className="space-y-1 max-h-64 overflow-y-auto">
                {Array.from(new Set([...selectedNote.relatedPaths, ...selectedNote.backlinkPaths]))
                  .map((p) => notesByPath[p])
                  .filter(Boolean)
                  .map((conn) => (
                    <button
                      key={conn.path}
                      type="button"
                      onClick={() => setSelectedId(conn.path)}
                      className="w-full text-left px-3 py-2 rounded-xl hover:bg-[var(--bg-subtle)] text-sm font-medium text-[var(--text-secondary)] truncate block cursor-pointer"
                    >
                      {conn.title}
                    </button>
                  ))}
              </div>
            </div>
          </div>
        ) : (
          <div className="h-full flex flex-col items-center justify-center text-center py-8 space-y-3 text-[var(--text-muted)]">
            <VerzolGraphPawIcon className="w-11 h-11 opacity-80" />
            <p className="text-sm font-medium leading-relaxed m-0">
              Chọn một nút để xem tóm tắt và liên kết.
            </p>
          </div>
        )}
      </aside>
    </div>
  )
}
