import React from 'react'
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom'
import { AppProvider, useApp } from './context/AppContext'
import { AppShell } from './components/AppShell'
import { CommandPalette } from './components/CommandPalette'
import { VerzolBuddy } from './components/VerzolBuddy'
import { TooltipProvider } from './components/ui/Tooltip'
import { DashboardPage } from './pages/DashboardPage'
import { SectionListPage } from './pages/SectionListPage'
import { NoteReaderPage } from './pages/NoteReaderPage'
import { CoursesPage } from './pages/CoursesPage'
import { CourseStudioPage } from './pages/CourseStudioPage'
import { KnowledgeGraphPage } from './pages/KnowledgeGraphPage'

function AppRoutes() {
  const { loading, error } = useApp()

  if (loading) {
    return (
      <div className="h-full flex items-center justify-center text-base font-semibold text-[var(--text-muted)]">
        Đang mở Studio...
      </div>
    )
  }

  if (error) {
    return (
      <div className="h-full flex items-center justify-center p-6 text-center">
        <div className="max-w-md space-y-2">
          <div className="font-bold text-base text-rose-600">Lỗi tải dữ liệu</div>
          <div className="text-sm text-slate-500">{error}</div>
        </div>
      </div>
    )
  }

  return (
    <>
      <AppShell>
        <Routes>
          <Route path="/" element={<DashboardPage />} />
          <Route path="/courses" element={<CoursesPage />} />
          <Route path="/courses/:courseSlug/:lessonId" element={<CourseStudioPage />} />
          <Route path="/section/:type" element={<SectionListPage />} />
          <Route path="/note/*" element={<NoteReaderPage />} />
          <Route path="/graph" element={<KnowledgeGraphPage />} />
          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </AppShell>
      <CommandPalette />
      <VerzolBuddy />
    </>
  )
}

export default function App() {
  return (
    <BrowserRouter
      basename={import.meta.env.BASE_URL}
      future={{ v7_startTransition: true, v7_relativeSplatPath: true }}
    >
      <AppProvider>
        <TooltipProvider>
          <AppRoutes />
        </TooltipProvider>
      </AppProvider>
    </BrowserRouter>
  )
}
