import React from 'react'

export interface VerzolIconProps extends React.SVGProps<SVGSVGElement> {
  active?: boolean
}

const INK = '#0B2240'
const COBALT = '#2255C4'
const COBALT_DARK = '#163B8C'
const ICE = '#8EE0FF'
const ICE_SOFT = '#DCEEFF'
const PEACH = '#FF9B85'
const CORAL = '#FF6B57'
const GOLD = '#FFD166'
const MINT = '#34D399'
const MINT_LIGHT = '#A7F3D0'
const SLATE = '#64748B'
const SLATE_DARK = '#475569'

function cx(base: string, extra?: string) {
  return extra ? `${base} ${extra}` : base
}

/**
 * 1. Tổng quan — La bàn có 2 chiếc tai nhọn lòng hồng cam của Verzol
 */
export function VerzolCompassIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      {/* Left & Right Corgi Ears */}
      <path
        d="M5.5 11.2L4.6 4.4C4.5 3.5 5.5 2.9 6.2 3.4L11.4 7.2Z"
        fill={COBALT}
        stroke={INK}
        strokeWidth="2"
        strokeLinejoin="round"
      />
      <path d="M6.4 9.5L5.9 5.5L9.4 8Z" fill={PEACH} />
      <path
        d="M22.5 11.2L23.4 4.4C23.5 3.5 22.5 2.9 21.8 3.4L16.6 7.2Z"
        fill={COBALT}
        stroke={INK}
        strokeWidth="2"
        strokeLinejoin="round"
      />
      <path d="M21.6 9.5L22.1 5.5L18.6 8Z" fill={PEACH} />

      {/* Compass Body */}
      <circle cx="14" cy="15.5" r="9.5" fill="#FFFFFF" stroke={INK} strokeWidth="2.1" />
      <path
        d="M20.8 9.2A8.2 8.2 0 0 1 8.2 21.3A8.5 8.5 0 0 0 20.8 9.2Z"
        fill={ICE_SOFT}
      />
      {/* Specular shine */}
      <circle cx="9.8" cy="11.2" r="1.1" fill={ICE} />

      {/* Diamond Compass Needle */}
      <path
        d="M14 15.5L18.6 10.9L15.6 16.9Z"
        fill={CORAL}
        stroke={INK}
        strokeWidth="1.6"
        strokeLinejoin="round"
      />
      <path
        d="M14 15.5L9.4 20.1L12.4 14.1Z"
        fill={COBALT}
        stroke={INK}
        strokeWidth="1.6"
        strokeLinejoin="round"
      />
      <circle cx="14" cy="15.5" r="1.7" fill="#FFFFFF" stroke={INK} strokeWidth="1.6" />
    </svg>
  )
}

/**
 * 2. Khóa học — Mũ tốt nghiệp có 2 tai nhọn lấp ló & tua rua hồng cam
 */
export function VerzolGradCapIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      {/* Peeking Corgi Ears */}
      <path
        d="M6.8 9.8L6.2 4.3C6.1 3.5 7 3 7.7 3.5L11.5 6.8Z"
        fill={COBALT}
        stroke={INK}
        strokeWidth="1.9"
        strokeLinejoin="round"
      />
      <path d="M7.6 8.3L7.3 5.2L9.9 7.3Z" fill={PEACH} />
      <path
        d="M21.2 9.8L21.8 4.3C21.9 3.5 21 3 20.3 3.5L16.5 6.8Z"
        fill={COBALT}
        stroke={INK}
        strokeWidth="1.9"
        strokeLinejoin="round"
      />
      <path d="M20.4 8.3L20.7 5.2L18.1 7.3Z" fill={PEACH} />

      {/* Cap Base with Verzol's White Blaze Stripe */}
      <path
        d="M7.2 13.8V19.6C7.2 21.6 10.3 23.2 14 23.2C17.7 23.2 20.8 21.6 20.8 19.6V13.8"
        fill={COBALT_DARK}
        stroke={INK}
        strokeWidth="2.1"
        strokeLinejoin="round"
      />
      <path d="M12.3 15.2H15.7V23H12.3V15.2Z" fill="#FFFFFF" />

      {/* Mortarboard Top */}
      <path
        d="M2.8 11.8L14 6.6L25.2 11.8L14 17L2.8 11.8Z"
        fill={COBALT}
        stroke={INK}
        strokeWidth="2.1"
        strokeLinejoin="round"
      />
      <path
        d="M6.2 11.8L14 8.3L21.8 11.8"
        stroke={ICE}
        strokeWidth="1.5"
        strokeLinecap="round"
      />

      {/* Peach Tassel */}
      <path
        d="M23.6 12.5V18.8"
        stroke={INK}
        strokeWidth="2"
        strokeLinecap="round"
      />
      <circle cx="23.6" cy="20.2" r="2.2" fill={PEACH} stroke={INK} strokeWidth="1.8" />
    </svg>
  )
}

/**
 * 3. Tri thức (10-knowledge) — Sổ tay xanh Cobalt in nổi đệm chân Paw trắng
 */
export function VerzolNotebookPawIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      {/* Peach Ribbon Tail */}
      <path
        d="M17.5 22.5V26L19.5 24.7L21.5 26V22.5"
        fill={PEACH}
        stroke={INK}
        strokeWidth="1.8"
        strokeLinejoin="round"
      />
      {/* Book Cover */}
      <rect
        x="5.5"
        y="3.5"
        width="17.5"
        height="20.5"
        rx="3.2"
        fill={COBALT}
        stroke={INK}
        strokeWidth="2.1"
      />
      {/* Darker Spine */}
      <path
        d="M5.5 6.7C5.5 4.9 6.9 3.5 8.7 3.5H9.6V24H8.7C6.9 24 5.5 22.6 5.5 20.8V6.7Z"
        fill={COBALT_DARK}
        stroke={INK}
        strokeWidth="1.9"
      />
      {/* White Paw Print Emblem */}
      <ellipse cx="16.2" cy="15.8" rx="2.9" ry="2.3" fill="#FFFFFF" />
      <circle cx="13.2" cy="11.8" r="1.25" fill="#FFFFFF" />
      <circle cx="16.2" cy="10.7" r="1.3" fill="#FFFFFF" />
      <circle cx="19.2" cy="11.8" r="1.25" fill="#FFFFFF" />
    </svg>
  )
}

/**
 * 4. Phát hiện (TIL) — Bình thí nghiệm sủi bọt xanh băng & sao lấp lánh
 */
export function VerzolFlaskIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      {/* Flask Glass */}
      <path
        d="M11.2 4.5H16.8V10.2L22.8 20.4C23.7 22 22.6 24 20.7 24H7.3C5.4 24 4.3 22 5.2 20.4L11.2 10.2V4.5Z"
        fill="#FFFFFF"
        stroke={INK}
        strokeWidth="2.1"
        strokeLinejoin="round"
      />
      {/* Ice-Blue Glowing Liquid */}
      <path
        d="M8.4 15.4C10.5 14.5 12.5 16.3 14.5 15.5C16.4 14.8 18.1 14.9 19.6 15.5L22.5 20.5C23.3 21.9 22.3 23.6 20.6 23.6H7.4C5.7 23.6 4.7 21.9 5.5 20.5L8.4 15.4Z"
        fill={ICE}
        stroke={INK}
        strokeWidth="1.8"
        strokeLinejoin="round"
      />
      {/* Rim */}
      <path
        d="M9.6 4.5H18.4"
        stroke={INK}
        strokeWidth="2.2"
        strokeLinecap="round"
      />
      {/* Bubbles */}
      <circle cx="12.4" cy="19.8" r="1.4" fill="#FFFFFF" />
      <circle cx="16.4" cy="18.6" r="1" fill="#FFFFFF" />
      {/* Cartoon Sparkle */}
      <path
        d="M22.2 4.2L23 6.2L25 7L23 7.8L22.2 9.8L21.4 7.8L19.4 7L21.4 6.2L22.2 4.2Z"
        fill={PEACH}
        stroke={INK}
        strokeWidth="1.4"
        strokeLinejoin="round"
      />
    </svg>
  )
}

/**
 * 5. Kinh nghiệm — Cặp táp công sở đeo chiếc cà vạt sọc chéo đặc trưng của Verzol
 */
export function VerzolBriefcaseTieIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      {/* Handle */}
      <path
        d="M10.2 8.5V6.2C10.2 5 11.2 4 12.4 4H15.6C16.8 4 17.8 5 17.8 6.2V8.5"
        stroke={INK}
        strokeWidth="2.1"
        strokeLinecap="round"
      />
      {/* Briefcase Body */}
      <rect
        x="3.5"
        y="8.2"
        width="21"
        height="15.5"
        rx="3.4"
        fill="#FFFFFF"
        stroke={INK}
        strokeWidth="2.1"
      />
      {/* Top Cobalt Flap */}
      <path
        d="M3.5 11.6C3.5 9.7 5 8.2 6.9 8.2H21.1C23 8.2 24.5 9.7 24.5 11.6V13.8H3.5V11.6Z"
        fill={COBALT}
        stroke={INK}
        strokeWidth="2"
      />
      {/* Verzol's Striped Tie in Center */}
      <path
        d="M12.2 12.2H15.8L16.8 19.3L14 22.2L11.2 19.3L12.2 12.2Z"
        fill={COBALT}
        stroke={INK}
        strokeWidth="1.8"
        strokeLinejoin="round"
      />
      <path d="M12.1 15.4L15.9 13.7" stroke={ICE} strokeWidth="1.6" strokeLinecap="round" />
      <path d="M11.7 18.6L16.3 16.5" stroke={ICE} strokeWidth="1.6" strokeLinecap="round" />
    </svg>
  )
}

/**
 * 6. Tài liệu (50-resources) — Chồng sách & con chuột máy tính xám Verzol hay gặm
 */
export function VerzolResourceMouseIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      {/* Bottom Cobalt Book */}
      <rect
        x="3.5"
        y="18.2"
        width="21"
        height="5.6"
        rx="2.2"
        fill={COBALT}
        stroke={INK}
        strokeWidth="2"
      />
      <rect x="17.5" y="19.5" width="5.5" height="3" rx="0.8" fill="#FFFFFF" />

      {/* Middle Peach Book */}
      <rect
        x="4.8"
        y="12.8"
        width="18.4"
        height="5.4"
        rx="2.2"
        fill={PEACH}
        stroke={INK}
        strokeWidth="2"
      />
      <rect x="6.5" y="14.1" width="5.2" height="2.8" rx="0.8" fill="#FFFFFF" />

      {/* Mouse Cord */}
      <path
        d="M18.8 7.5C21.5 6.5 22.8 4.2 21.2 3.2"
        stroke={INK}
        strokeWidth="1.8"
        strokeLinecap="round"
      />
      {/* Verzol's Grey Computer Mouse on Top */}
      <rect
        x="8.5"
        y="4.2"
        width="10.5"
        height="8.6"
        rx="4.3"
        fill={SLATE}
        stroke={INK}
        strokeWidth="2"
      />
      <path d="M13.75 4.5V8.8" stroke={INK} strokeWidth="1.6" strokeLinecap="round" />
      <rect
        x="12.7"
        y="5.8"
        width="2.1"
        height="3.1"
        rx="1"
        fill={ICE}
        stroke={INK}
        strokeWidth="1.3"
      />
      <path d="M9.5 10.6H18" stroke={SLATE_DARK} strokeWidth="1.2" opacity="0.5" />
    </svg>
  )
}

/**
 * 7. Thuật ngữ (60-glossary) — Thẻ từ điển A-Z mũm mĩm đính khuy hồng cam
 */
export function VerzolGlossaryTagIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      {/* Tag Card */}
      <path
        d="M6 8.8L14 3.8L22 8.8V22C22 23.4 20.9 24.5 19.5 24.5H8.5C7.1 24.5 6 23.4 6 22V8.8Z"
        fill="#FFFFFF"
        stroke={INK}
        strokeWidth="2.1"
        strokeLinejoin="round"
      />
      {/* Top Cobalt Banner */}
      <path
        d="M6 8.8L14 3.8L22 8.8V12.2H6V8.8Z"
        fill={COBALT}
        stroke={INK}
        strokeWidth="2"
        strokeLinejoin="round"
      />
      <circle cx="14" cy="8.4" r="1.8" fill={PEACH} stroke={INK} strokeWidth="1.5" />

      {/* Crisp A - Z */}
      <path
        d="M9.3 20.5L11.3 15.2L13.3 20.5M9.9 19.1H12.7"
        stroke={INK}
        strokeWidth="1.9"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <path
        d="M15.4 15.4H18.9L15.4 20.5H18.9"
        stroke={COBALT}
        strokeWidth="1.9"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </svg>
  )
}

/**
 * 8. Bản đồ (Knowledge Graph) — Mạng lưới chòm sao tri thức đa sắc
 */
export function VerzolGraphPawIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      {/* Connecting Edges */}
      <path
        d="M14 14L6.5 7.2M14 14L21.8 6.8M14 14L6.5 21.2M14 14L21.5 20.8"
        stroke={INK}
        strokeWidth="2.2"
        strokeLinecap="round"
      />
      {/* Satellite Nodes */}
      <circle cx="6.5" cy="7.2" r="3" fill="#FFFFFF" stroke={INK} strokeWidth="1.9" />
      <circle cx="21.8" cy="6.8" r="3.3" fill={ICE} stroke={INK} strokeWidth="1.9" />
      <circle cx="6.5" cy="21.2" r="3.3" fill={PEACH} stroke={INK} strokeWidth="1.9" />
      <circle cx="21.5" cy="20.8" r="2.9" fill={MINT} stroke={INK} strokeWidth="1.9" />

      {/* Center Hub Node */}
      <circle cx="14" cy="14" r="5.3" fill={COBALT} stroke={INK} strokeWidth="2.1" />
      <circle cx="14" cy="14" r="2" fill="#FFFFFF" />
    </svg>
  )
}

/**
 * 9. Cục Xương Thưởng (Bones) — Cục xương mũm mĩm cel-shaded kèm tia sáng
 */
export function VerzolBoneIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      <g transform="rotate(-35 14 14)">
        <path
          d="M9.5 11.7C8.6 9.1 5 9 4.2 11.3C3.7 12.7 4.6 13.7 5.7 14C4.6 14.3 3.7 15.3 4.2 16.7C5 19 8.6 18.9 9.5 16.3H18.5C19.4 18.9 23 19 23.8 16.7C24.3 15.3 23.4 14.3 22.3 14C23.4 13.7 24.3 12.7 23.8 11.3C23 9 19.4 9.1 18.5 11.7H9.5Z"
          fill="#FFFFFF"
          stroke={INK}
          strokeWidth="2.1"
          strokeLinejoin="round"
        />
        <path
          d="M9.8 14.8H18.2"
          stroke={ICE_SOFT}
          strokeWidth="2.1"
          strokeLinecap="round"
        />
      </g>
      {/* Golden Sparkle */}
      <path
        d="M21.5 4.2L22.2 6L24 6.7L22.2 7.4L21.5 9.2L20.8 7.4L19 6.7L20.8 6L21.5 4.2Z"
        fill={GOLD}
        stroke={INK}
        strokeWidth="1.3"
        strokeLinejoin="round"
      />
    </svg>
  )
}

/**
 * 10. Chuỗi Ngày Học (Streak Flame) — Ngọn lửa 2 tầng Cam đào & Vàng ấm
 */
export function VerzolFlameIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      <path
        d="M14.6 3.4C14.9 7.2 19.2 9.2 20.8 13.1C22.3 16.8 20.6 21.6 16.5 23.4C12.1 25.3 6.8 22.5 6.2 17.6C5.8 14.3 7.6 11.4 9.4 9.8C9.1 11.8 10.2 13 11.2 13.3C10.5 9.8 12.2 5.9 14.6 3.4Z"
        fill={CORAL}
        stroke={INK}
        strokeWidth="2.1"
        strokeLinejoin="round"
      />
      <path
        d="M14.4 12.2C15.5 14 17.5 15.3 17.5 18C17.5 20.3 15.8 22 13.7 22C11.6 22 10.1 20.3 10.4 18.1C10.7 16.1 12.6 14.6 14.4 12.2Z"
        fill={GOLD}
        stroke={INK}
        strokeWidth="1.7"
        strokeLinejoin="round"
      />
      <circle cx="9.6" cy="16.5" r="1" fill="#FFFFFF" />
    </svg>
  )
}

/**
 * 11. SQL Lab / Code — Khối trụ Database xanh băng kèm huy hiệu `>_`
 */
export function VerzolSqlLabIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      {/* Cylinder Body */}
      <path
        d="M4.5 7.8V19.2C4.5 21.1 8.1 22.6 12.5 22.6C16.9 22.6 20.5 21.1 20.5 19.2V7.8"
        fill={COBALT}
        stroke={INK}
        strokeWidth="2.1"
      />
      {/* Top Ice Lid */}
      <ellipse
        cx="12.5"
        cy="7.8"
        rx="8"
        ry="3.2"
        fill={ICE}
        stroke={INK}
        strokeWidth="2.1"
      />
      {/* Mid Ring */}
      <path
        d="M4.5 13.4C4.5 15.2 8.1 16.6 12.5 16.6"
        stroke={ICE}
        strokeWidth="1.7"
        strokeLinecap="round"
      />

      {/* Peach Terminal Badge >_ */}
      <rect
        x="13.8"
        y="13.8"
        width="10.7"
        height="9.8"
        rx="2.8"
        fill={PEACH}
        stroke={INK}
        strokeWidth="2"
      />
      <path
        d="M16.4 16.9L18.5 18.7L16.4 20.5M19.8 20.5H21.9"
        stroke={INK}
        strokeWidth="1.8"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </svg>
  )
}

/**
 * 12. Cúp Thành Tích (Trophy) — Cúp Vàng-Đào mũm mĩm đế xanh Cobalt
 */
export function VerzolTrophyIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      {/* Side Handles */}
      <path
        d="M7.5 7.5H5.2C4.1 7.5 3.4 8.5 3.7 9.6C4.2 11.7 5.8 13.2 8 13.4"
        stroke={INK}
        strokeWidth="2"
        strokeLinecap="round"
      />
      <path
        d="M20.5 7.5H22.8C23.9 7.5 24.6 8.5 24.3 9.6C23.8 11.7 22.2 13.2 20 13.4"
        stroke={INK}
        strokeWidth="2"
        strokeLinecap="round"
      />
      {/* Cup */}
      <path
        d="M7.5 5.2H20.5V11.8C20.5 15.4 17.6 18.2 14 18.2C10.4 18.2 7.5 15.4 7.5 11.8V5.2Z"
        fill={GOLD}
        stroke={INK}
        strokeWidth="2.1"
        strokeLinejoin="round"
      />
      {/* Stem & Cobalt Base */}
      <path d="M14 18.2V21.5" stroke={INK} strokeWidth="2.2" />
      <rect
        x="8.8"
        y="21.2"
        width="10.4"
        height="3.3"
        rx="1.5"
        fill={COBALT}
        stroke={INK}
        strokeWidth="1.9"
      />
      {/* White Shine */}
      <path d="M10.4 8.2V11.4" stroke="#FFFFFF" strokeWidth="1.8" strokeLinecap="round" />
    </svg>
  )
}

/**
 * 13. Mục tiêu Quý (Target) — Bia hồng tâm cắm phi tiêu xanh băng
 */
export function VerzolTargetIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      <circle cx="13.5" cy="14.5" r="9.5" fill={COBALT} stroke={INK} strokeWidth="2.1" />
      <circle cx="13.5" cy="14.5" r="6.2" fill="#FFFFFF" stroke={INK} strokeWidth="1.8" />
      <circle cx="13.5" cy="14.5" r="2.9" fill={PEACH} stroke={INK} strokeWidth="1.7" />
      {/* Feathered Dart */}
      <path d="M13.8 14.2L22.5 5.5" stroke={INK} strokeWidth="2.1" strokeLinecap="round" />
      <path
        d="M20.2 4.2L23.8 4.2L23.8 7.8L21.2 6.8L20.2 4.2Z"
        fill={ICE}
        stroke={INK}
        strokeWidth="1.6"
        strokeLinejoin="round"
      />
    </svg>
  )
}

/**
 * 14. Pomodoro Focus 25p — Đồng hồ bấm giờ có 2 tai nhọn của Verzol
 */
export function VerzolTimerIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      {/* Top Plunger */}
      <path d="M12 3.6H16M14 3.6V6" stroke={INK} strokeWidth="2.1" strokeLinecap="round" />
      {/* Mini Corgi Ears */}
      <path
        d="M5.8 10.6L5 5.4L9.8 7.6Z"
        fill={PEACH}
        stroke={INK}
        strokeWidth="1.8"
        strokeLinejoin="round"
      />
      <path
        d="M22.2 10.6L23 5.4L18.2 7.6Z"
        fill={PEACH}
        stroke={INK}
        strokeWidth="1.8"
        strokeLinejoin="round"
      />
      {/* Clock Face */}
      <circle cx="14" cy="15.6" r="9" fill="#FFFFFF" stroke={INK} strokeWidth="2.1" />
      {/* 25m Active Sector */}
      <path d="M14 15.6V8.6A7 7 0 0 1 20.3 18.6L14 15.6Z" fill={ICE} />
      <path
        d="M14 10.4V15.6L17.6 17.6"
        stroke={INK}
        strokeWidth="2"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </svg>
  )
}

/**
 * 15. Đố nhanh / Quiz — Bong bóng hội thoại xanh băng kèm tia chớp hồng cam
 */
export function VerzolQuizBoltIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      <path
        d="M6.8 4.5H21.2C22.9 4.5 24.2 5.8 24.2 7.5V17.5C24.2 19.2 22.9 20.5 21.2 20.5H12.5L7.6 24.2V20.5H6.8C5.1 20.5 3.8 19.2 3.8 17.5V7.5C3.8 5.8 5.1 4.5 6.8 4.5Z"
        fill={ICE_SOFT}
        stroke={INK}
        strokeWidth="2.1"
        strokeLinejoin="round"
      />
      <path
        d="M15.2 6.8L10.6 13.2H14.2L12.8 18.5L17.8 11.8H14.2L15.2 6.8Z"
        fill={PEACH}
        stroke={INK}
        strokeWidth="1.7"
        strokeLinejoin="round"
      />
    </svg>
  )
}

/**
 * 16. Mẹo SQL / Hint — Ngôi sao lớn Vàng-Đào & sao phụ xanh băng
 */
export function VerzolSparkleTipIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      <path
        d="M12.2 3.8L14.5 10.2L20.8 12.5L14.5 14.8L12.2 21.2L9.9 14.8L3.6 12.5L9.9 10.2L12.2 3.8Z"
        fill={GOLD}
        stroke={INK}
        strokeWidth="2"
        strokeLinejoin="round"
      />
      <path
        d="M21.2 16.5L22.3 19.4L25.2 20.5L22.3 21.6L21.2 24.5L20.1 21.6L17.2 20.5L20.1 19.4L21.2 16.5Z"
        fill={ICE}
        stroke={INK}
        strokeWidth="1.7"
        strokeLinejoin="round"
      />
    </svg>
  )
}

/**
 * 17. Huy hiệu Hoàn thành (Check Badge) — Tích xanh Mint mũm mĩm
 */
export function VerzolCheckBadgeIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      <circle cx="14" cy="14" r="10" fill={MINT} stroke={INK} strokeWidth="2.1" />
      <path d="M8.2 9.5A7.5 7.5 0 0 1 18.5 7.6" stroke={MINT_LIGHT} strokeWidth="1.8" strokeLinecap="round" />
      <path
        d="M9.6 14.3L12.6 17.4L18.8 10.9"
        stroke="#FFFFFF"
        strokeWidth="2.8"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <path
        d="M9.6 14.3L12.6 17.4L18.8 10.9"
        stroke={INK}
        strokeWidth="1.4"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </svg>
  )
}

/**
 * 18. Tìm kiếm (Ctrl+K) — Kính lúp xanh Cobalt cán hồng đào
 */
export function VerzolSearchIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      {/* Peach Handle */}
      <path
        d="M17.6 17.6L23.5 23.5"
        stroke={INK}
        strokeWidth="4.6"
        strokeLinecap="round"
      />
      <path
        d="M17.6 17.6L23.5 23.5"
        stroke={PEACH}
        strokeWidth="2.2"
        strokeLinecap="round"
      />
      {/* Cobalt Rim & Ice Lens */}
      <circle cx="12.2" cy="12.2" r="7.8" fill={COBALT} stroke={INK} strokeWidth="2.1" />
      <circle cx="12.2" cy="12.2" r="5.3" fill={ICE_SOFT} stroke={INK} strokeWidth="1.6" />
      <path d="M9.5 10.2L11.8 8.6" stroke="#FFFFFF" strokeWidth="1.8" strokeLinecap="round" />
    </svg>
  )
}

/**
 * 19. Mặt Trời & Mặt Trăng (Theme Toggle)
 */
export function VerzolSunIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      <path
        d="M14 3.2V5.6M14 22.4V24.8M3.2 14H5.6M22.4 14H24.8M6.4 6.4L8.1 8.1M19.9 19.9L21.6 21.6M21.6 6.4L19.9 8.1M8.1 19.9L6.4 21.6"
        stroke={PEACH}
        strokeWidth="2.4"
        strokeLinecap="round"
      />
      <circle cx="14" cy="14" r="6" fill={GOLD} stroke={INK} strokeWidth="2.1" />
      <circle cx="12" cy="12" r="1.1" fill="#FFFFFF" />
    </svg>
  )
}

export function VerzolMoonIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      <path
        d="M20.8 16.8A8.5 8.5 0 0 1 11.2 7.2A8.5 8.5 0 1 0 20.8 16.8Z"
        fill={ICE}
        stroke={INK}
        strokeWidth="2.1"
        strokeLinejoin="round"
      />
      <path
        d="M19.5 5.2L20.2 7L22 7.7L20.2 8.4L19.5 10.2L18.8 8.4L17 7.7L18.8 7L19.5 5.2Z"
        fill={PEACH}
        stroke={INK}
        strokeWidth="1.3"
        strokeLinejoin="round"
      />
    </svg>
  )
}

/**
 * 20. Ghim Ghi Chú (Bookmark) & Sao Lưu (Backup)
 */
export function VerzolBookmarkIcon({ active, className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      <path
        d="M7.5 5.8C7.5 4.5 8.5 3.5 9.8 3.5H18.2C19.5 3.5 20.5 4.5 20.5 5.8V23.8L14 19.6L7.5 23.8V5.8Z"
        fill={active ? PEACH : ICE_SOFT}
        stroke={INK}
        strokeWidth="2.1"
        strokeLinejoin="round"
      />
      <path
        d="M7.5 5.8C7.5 4.5 8.5 3.5 9.8 3.5H18.2C19.5 3.5 20.5 4.5 20.5 5.8V8.8H7.5V5.8Z"
        fill={COBALT}
        stroke={INK}
        strokeWidth="1.9"
      />
    </svg>
  )
}

export function VerzolBackupIcon({ className, ...props }: VerzolIconProps) {
  return (
    <svg
      viewBox="0 0 28 28"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={cx('vk-icon shrink-0', className)}
      {...props}
    >
      <rect
        x="4.5"
        y="4.5"
        width="19"
        height="19"
        rx="3.8"
        fill={ICE_SOFT}
        stroke={INK}
        strokeWidth="2.1"
      />
      <path
        d="M8.8 4.5H17.5V10.5H8.8V4.5Z"
        fill="#FFFFFF"
        stroke={INK}
        strokeWidth="1.8"
        strokeLinejoin="round"
      />
      <rect
        x="7.8"
        y="14"
        width="12.4"
        height="9.5"
        rx="1.8"
        fill={COBALT}
        stroke={INK}
        strokeWidth="1.8"
      />
      <circle cx="20.5" cy="20.5" r="4.5" fill={MINT} stroke={INK} strokeWidth="1.9" />
      <path
        d="M18.6 20.5L20 21.9L22.6 19.1"
        stroke={INK}
        strokeWidth="1.8"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </svg>
  )
}
