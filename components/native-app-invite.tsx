"use client"

import { useEffect, useMemo, useState, type ReactNode } from "react"
import { AnimatePresence, motion, useDragControls, useReducedMotion } from "framer-motion"
import { format } from "date-fns"
import { APP_STORE_URL, GOOGLE_GROUP_JOIN_URL, PLAY_OPT_IN_URL } from "@/lib/app-links"
import { BAHRAIN_CENTER } from "@/lib/bahrain-cities"
import { getPrayerTimes, type PrayerTimes } from "@/lib/get-prayer-times"
import { cn } from "@/lib/utils"

const DISMISS_KEY = "native-app-invite-dismissed-at"
const DISMISS_WINDOW_MS = 7 * 24 * 60 * 60 * 1000
const SHOW_DELAY_MS = 1800

const WIDGET_PRAYERS = ["fajr", "dhuhr", "asr", "maghrib", "isha"] as const
type WidgetPrayer = (typeof WIDGET_PRAYERS)[number]
type InvitePlatform = "ios" | "android" | "desktop"

const PRAYER_LABELS: Record<WidgetPrayer, string> = {
  fajr: "Fajr",
  dhuhr: "Dhuhr",
  asr: "Asr",
  maghrib: "Maghrib",
  isha: "Isha",
}

const PILLS = ["Offline", "No tracking", "Widget"] as const
const PILL_DELAYS_MS = [200, 260, 320]

function isStandaloneDisplay(): boolean {
  if (typeof window === "undefined") return false

  return (
    window.matchMedia("(display-mode: standalone)").matches ||
    ("standalone" in window.navigator && Boolean((window.navigator as Navigator & { standalone?: boolean }).standalone))
  )
}

function detectInvitePlatform(): InvitePlatform {
  if (typeof window === "undefined") return "desktop"

  const ua = window.navigator.userAgent
  const platform = window.navigator.platform?.toLowerCase() ?? ""
  const touchPoints = window.navigator.maxTouchPoints || 0

  if (/iPhone|iPad|iPod/i.test(ua) || (platform === "macintel" && touchPoints > 1)) {
    return "ios"
  }

  if (/Android/i.test(ua)) return "android"

  return "desktop"
}

function wasRecentlyDismissed(): boolean {
  try {
    const dismissedAt = window.localStorage.getItem(DISMISS_KEY)
    if (!dismissedAt) return false
    return Number(dismissedAt) > Date.now() - DISMISS_WINDOW_MS
  } catch {
    return false
  }
}

function rememberDismissal() {
  try {
    window.localStorage.setItem(DISMISS_KEY, Date.now().toString())
  } catch {
    // Ignore storage failures; the sheet is still dismissible in memory.
  }
}

function formatWidgetTime(time24: string): string {
  const [hours, minutes] = time24.split(":").map(Number)
  const hour = hours % 12 || 12
  return `${hour}:${String(minutes).padStart(2, "0")}`
}

function hijriHeader(date: Date): string {
  try {
    return new Intl.DateTimeFormat("en-GB", {
      calendar: "islamic-umalqura",
      day: "numeric",
      month: "short",
      year: "numeric",
    }).format(date)
  } catch {
    return format(date, "d MMM")
  }
}

function nextWidgetPrayer(times: PrayerTimes, now: Date): WidgetPrayer {
  const currentMinutes = now.getHours() * 60 + now.getMinutes()

  for (const name of WIDGET_PRAYERS) {
    const [hours, minutes] = times[name].split(":").map(Number)
    if (hours * 60 + minutes > currentMinutes) return name
  }

  return "fajr"
}

const springEnter = { type: "spring" as const, stiffness: 340, damping: 26, mass: 0.85 }
const easeExit = { type: "tween" as const, ease: [0.32, 0, 0.67, 0] as const, duration: 0.32 }

function CornerStar({ className }: { className: string }) {
  return (
    <svg className={className} width="8" height="8" viewBox="0 0 24 24" aria-hidden="true">
      <path
        fill="#C69B45"
        fillOpacity="0.45"
        d="M12 2l2.12 6.12L20.49 6 15.88 12l4.61 6-6.37-2.12L12 22l-2.12-6.12L3.51 18 8.12 12 3.51 6l6.37 2.12Z"
      />
    </svg>
  )
}

function MiniWidget({ reduceMotion }: { reduceMotion: boolean }) {
  const preview = useMemo(() => {
    const now = new Date()
    const times = getPrayerTimes(BAHRAIN_CENTER, format(now, "yyyy-MM-dd"))
    return {
      hijri: hijriHeader(now),
      times,
      next: nextWidgetPrayer(times, now),
    }
  }, [])

  return (
    <motion.div
      initial={reduceMotion ? { opacity: 0 } : { opacity: 0, y: 18, rotate: -8, scale: 0.92 }}
      animate={reduceMotion ? { opacity: 1 } : { opacity: 1, y: 0, rotate: -2.4, scale: 1 }}
      transition={reduceMotion ? { duration: 0.15 } : { ...springEnter, delay: 0.08 }}
      className="mx-auto w-[min(100%,20.5rem)] origin-bottom"
      style={{ transformOrigin: "50% 80%" }}
    >
      <motion.div
        animate={reduceMotion ? undefined : { y: [0, -5, 0] }}
        transition={reduceMotion ? undefined : { duration: 4.6, repeat: Infinity, ease: "easeInOut" }}
        className="relative overflow-hidden rounded-[18px] px-2 py-1.5 shadow-[0_18px_40px_-18px_rgba(16,24,16,0.45)]"
        style={{ background: "#FAF8F4", border: "1px solid #70C69B45" }}
      >
        <div className="pointer-events-none absolute inset-[3px] rounded-[12px] border border-[#C69B45]/15" />
        <CornerStar className="absolute left-1.5 top-1.5" />
        <CornerStar className="absolute right-1.5 top-1.5" />
        <CornerStar className="absolute bottom-1.5 left-1.5" />
        <CornerStar className="absolute bottom-1.5 right-1.5" />

        <div className="flex items-center justify-between px-2.5 pt-0.5">
          <p className="text-[10px] font-medium leading-none tracking-wide" style={{ color: "#8F6A1C" }}>
            {preview.hijri}
          </p>
          <p className="text-[10px] font-semibold leading-none" style={{ color: "#8F6A1C" }}>
            Bahrain
          </p>
        </div>

        <div className="mt-1.5 grid grid-cols-5 px-0.5 pb-0.5">
          {WIDGET_PRAYERS.map((name) => {
            const isNext = name === preview.next
            return (
              <div key={name} className="flex flex-col items-center gap-0.5">
                <span
                  className="text-[8px] font-bold leading-none"
                  style={{ color: isNext ? "#028548" : "transparent" }}
                  aria-hidden={!isNext}
                >
                  ●
                </span>
                <span
                  className="text-[10px] font-medium leading-none"
                  style={{ color: isNext ? "#028548" : "#4D5854" }}
                >
                  {PRAYER_LABELS[name]}
                </span>
                <span
                  className="text-[12px] font-bold tabular-nums leading-none"
                  style={{ color: isNext ? "#028548" : "#141F1B" }}
                >
                  {formatWidgetTime(preview.times[name])}
                </span>
              </div>
            )
          })}
        </div>
      </motion.div>
    </motion.div>
  )
}

function PrimaryButton({
  children,
  href,
  onClick,
  reduceMotion,
  pulse = true,
  className,
}: {
  children: ReactNode
  href?: string
  onClick?: () => void
  reduceMotion: boolean
  pulse?: boolean
  className?: string
}) {
  const pulseAnim =
    reduceMotion || !pulse
      ? undefined
      : {
          boxShadow: ["0 0 0 0 rgba(5, 150, 105, 0.45)", "0 0 0 12px rgba(5, 150, 105, 0)"],
        }

  const classNames = cn(
    "inline-flex min-h-11 w-full items-center justify-center rounded-2xl bg-emerald-600 px-4 py-2.5 text-sm font-semibold text-white transition hover:bg-emerald-700",
    className
  )

  if (href) {
    return (
      <motion.a
        href={href}
        className={classNames}
        animate={pulseAnim}
        transition={reduceMotion || !pulse ? undefined : { duration: 2.8, repeat: Infinity, ease: "easeOut" }}
      >
        {children}
      </motion.a>
    )
  }

  return (
    <motion.button
      type="button"
      onClick={onClick}
      className={classNames}
      animate={pulseAnim}
      transition={reduceMotion || !pulse ? undefined : { duration: 2.8, repeat: Infinity, ease: "easeOut" }}
    >
      {children}
    </motion.button>
  )
}

const stepPulse = {
  boxShadow: ["0 0 0 0 rgba(5, 150, 105, 0.45)", "0 0 0 12px rgba(5, 150, 105, 0)"],
}

function AndroidSteps({
  joined,
  onJoin,
  reduceMotion,
}: {
  joined: boolean
  onJoin: () => void
  reduceMotion: boolean
}) {
  const pulseTransition = reduceMotion ? undefined : { duration: 2.8, repeat: Infinity, ease: "easeOut" as const }

  return (
    <div className="grid gap-2">
      <motion.a
        href={GOOGLE_GROUP_JOIN_URL}
        target="_blank"
        rel="noopener noreferrer"
        onClick={onJoin}
        animate={!joined && !reduceMotion ? stepPulse : undefined}
        transition={!joined ? pulseTransition : undefined}
        className={cn(
          "flex min-h-12 items-center gap-3 rounded-2xl px-4 py-3 text-left transition",
          joined
            ? "bg-emerald-50 text-emerald-900"
            : "bg-emerald-600 text-white shadow-lg shadow-emerald-800/20 hover:bg-emerald-700"
        )}
      >
        <span
          className={cn(
            "flex h-7 w-7 shrink-0 items-center justify-center rounded-full text-xs font-bold",
            joined ? "bg-emerald-700 text-white" : "bg-white/20 text-white"
          )}
        >
          {joined ? "✓" : "1"}
        </span>
        <span className="min-w-0 flex-1">
          <span className={cn("block text-sm font-semibold", joined ? "text-emerald-950" : "text-white")}>
            Join testers
          </span>
          <span className={cn("block text-xs", joined ? "text-emerald-800/70" : "text-emerald-50")}>
            Takes a second. Then come back.
          </span>
        </span>
        {joined ? null : (
          <svg className="h-4 w-4 shrink-0 text-white/90" viewBox="0 0 24 24" fill="none" aria-hidden="true">
            <path
              d="M7 17 17 7M8 7h9v9"
              stroke="currentColor"
              strokeWidth="2"
              strokeLinecap="round"
              strokeLinejoin="round"
            />
          </svg>
        )}
      </motion.a>

      <motion.a
        href={PLAY_OPT_IN_URL}
        target="_blank"
        rel="noopener noreferrer"
        animate={joined && !reduceMotion ? stepPulse : undefined}
        transition={joined ? pulseTransition : undefined}
        className={cn(
          "flex min-h-12 items-center gap-3 rounded-2xl px-4 py-3 text-left transition",
          joined
            ? "bg-emerald-600 text-white shadow-lg shadow-emerald-800/20 hover:bg-emerald-700"
            : "bg-slate-100 text-slate-800 hover:bg-slate-200"
        )}
      >
        <span
          className={cn(
            "flex h-7 w-7 shrink-0 items-center justify-center rounded-full text-xs font-bold",
            joined ? "bg-white/20 text-white" : "bg-slate-400 text-white"
          )}
        >
          2
        </span>
        <span className="min-w-0 flex-1">
          <span className={cn("block text-sm font-semibold", joined ? "text-white" : "text-slate-800")}>
            Install the app
          </span>
          <span className={cn("block text-xs", joined ? "text-emerald-50" : "text-slate-500")}>
            After you join, Play lets you in.
          </span>
        </span>
        {joined ? (
          <svg className="h-4 w-4 shrink-0 text-white/90" viewBox="0 0 24 24" fill="none" aria-hidden="true">
            <path
              d="M7 17 17 7M8 7h9v9"
              stroke="currentColor"
              strokeWidth="2"
              strokeLinecap="round"
              strokeLinejoin="round"
            />
          </svg>
        ) : null}
      </motion.a>
    </div>
  )
}

export function NativeAppInvite() {
  const reduceMotion = Boolean(useReducedMotion())
  const dragControls = useDragControls()
  const [visible, setVisible] = useState(false)
  const [platform, setPlatform] = useState<InvitePlatform>("desktop")
  const [androidSteps, setAndroidSteps] = useState(false)
  const [joinedGroup, setJoinedGroup] = useState(false)

  useEffect(() => {
    if (isStandaloneDisplay() || wasRecentlyDismissed()) return

    setPlatform(detectInvitePlatform())
    const timer = window.setTimeout(() => setVisible(true), SHOW_DELAY_MS)

    return () => window.clearTimeout(timer)
  }, [])

  useEffect(() => {
    if (!visible) return

    const onKey = (event: KeyboardEvent) => {
      if (event.key === "Escape") dismiss()
    }

    window.addEventListener("keydown", onKey)
    return () => window.removeEventListener("keydown", onKey)
  }, [visible])

  const dismiss = () => {
    setVisible(false)
    rememberDismissal()
  }

  return (
    <AnimatePresence>
      {visible ? (
        <motion.div
          className="fixed inset-0 z-50 flex items-end justify-center sm:items-end"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={{ duration: reduceMotion ? 0.12 : 0.25 }}
        >
          <button
            type="button"
            aria-label="Dismiss invite"
            onClick={dismiss}
            className="absolute inset-0 bg-emerald-950/20 backdrop-blur-[2px]"
          />

          <motion.div
            role="dialog"
            aria-modal="true"
            aria-labelledby="native-app-invite-title"
            initial={reduceMotion ? { opacity: 0 } : { y: "110%" }}
            animate={reduceMotion ? { opacity: 1 } : { y: 0 }}
            exit={reduceMotion ? { opacity: 0, transition: { duration: 0.12 } } : { y: "110%", transition: easeExit }}
            transition={reduceMotion ? { duration: 0.12 } : springEnter}
            drag={reduceMotion ? false : "y"}
            dragListener={false}
            dragControls={dragControls}
            dragConstraints={{ top: 0, bottom: 0 }}
            dragElastic={{ top: 0.04, bottom: 0.55 }}
            onDragEnd={(_, info) => {
              if (info.offset.y > 90 || info.velocity.y > 700) dismiss()
            }}
            className="relative z-10 w-full max-w-md px-3 pb-[max(0.75rem,env(safe-area-inset-bottom))]"
          >
            <div className="overflow-hidden rounded-[1.75rem] border border-emerald-900/10 bg-white/95 shadow-2xl shadow-emerald-950/20 backdrop-blur-xl">
              <div
                className="flex cursor-grab justify-center pt-2.5 active:cursor-grabbing"
                onPointerDown={(event) => dragControls.start(event)}
              >
                <div className="h-1.5 w-10 rounded-full bg-slate-300/90" />
              </div>

              <div className="space-y-4 px-4 pb-4 pt-3">
                <MiniWidget reduceMotion={reduceMotion} />

                <div className="text-center">
                  <motion.p
                    initial={reduceMotion ? { opacity: 0 } : { opacity: 0, y: 8 }}
                    animate={{ opacity: 1, y: 0 }}
                    transition={reduceMotion ? { duration: 0.12 } : { delay: 0.08, duration: 0.35 }}
                    className="text-[11px] font-semibold uppercase tracking-[0.22em] text-emerald-700/80"
                  >
                    On your Home Screen
                  </motion.p>
                  <motion.h2
                    id="native-app-invite-title"
                    initial={reduceMotion ? { opacity: 0 } : { opacity: 0, y: 8 }}
                    animate={{ opacity: 1, y: 0 }}
                    transition={reduceMotion ? { duration: 0.12 } : { delay: 0.14, duration: 0.35 }}
                    className="mt-1 text-pretty text-xl font-bold leading-snug text-slate-900"
                  >
                    Glance at today&apos;s times without opening anything
                  </motion.h2>
                  <motion.p
                    initial={reduceMotion ? { opacity: 0 } : { opacity: 0, y: 8 }}
                    animate={{ opacity: 1, y: 0 }}
                    transition={reduceMotion ? { duration: 0.12 } : { delay: 0.18, duration: 0.35 }}
                    className="mt-1.5 text-sm leading-6 text-slate-600"
                  >
                    Fully offline. Nothing leaves the phone. Bahrain-accurate.
                  </motion.p>
                </div>

                <div className="flex flex-wrap justify-center gap-1.5">
                  {PILLS.map((pill, index) => (
                    <motion.span
                      key={pill}
                      initial={reduceMotion ? { opacity: 0 } : { opacity: 0, y: 6 }}
                      animate={{ opacity: 1, y: 0 }}
                      transition={
                        reduceMotion
                          ? { duration: 0.12 }
                          : { delay: PILL_DELAYS_MS[index] / 1000, duration: 0.3 }
                      }
                      className="rounded-full bg-emerald-50 px-2.5 py-1 text-[11px] font-semibold text-emerald-800"
                    >
                      {pill}
                    </motion.span>
                  ))}
                </div>

                <motion.div
                  initial={reduceMotion ? { opacity: 0 } : { opacity: 0, y: 10 }}
                  animate={{ opacity: 1, y: 0 }}
                  transition={reduceMotion ? { duration: 0.12 } : { delay: 0.38, duration: 0.35 }}
                >
                  <AnimatePresence mode="wait" initial={false}>
                    {androidSteps ? (
                      <motion.div
                        key="steps"
                        initial={{ opacity: 0, y: 8 }}
                        animate={{ opacity: 1, y: 0 }}
                        exit={{ opacity: 0, y: -8 }}
                        transition={{ duration: reduceMotion ? 0.12 : 0.22 }}
                      >
                        <AndroidSteps
                          joined={joinedGroup}
                          onJoin={() => setJoinedGroup(true)}
                          reduceMotion={reduceMotion}
                        />
                      </motion.div>
                    ) : (
                      <motion.div
                        key="cta"
                        initial={{ opacity: 0 }}
                        animate={{ opacity: 1 }}
                        exit={{ opacity: 0, y: -8 }}
                        transition={{ duration: reduceMotion ? 0.12 : 0.22 }}
                        className="flex flex-col gap-2 sm:flex-row"
                      >
                        {platform !== "android" ? (
                          <PrimaryButton href={APP_STORE_URL} reduceMotion={reduceMotion} pulse>
                            Get pray.bh
                          </PrimaryButton>
                        ) : null}
                        {platform !== "ios" ? (
                          <PrimaryButton
                            reduceMotion={reduceMotion}
                            pulse={platform === "android"}
                            onClick={() => setAndroidSteps(true)}
                            className={platform === "desktop" ? "bg-slate-900 hover:bg-slate-800" : undefined}
                          >
                            Put it on my Home Screen
                          </PrimaryButton>
                        ) : null}
                      </motion.div>
                    )}
                  </AnimatePresence>
                </motion.div>

                <button
                  type="button"
                  onClick={dismiss}
                  className="mx-auto block min-h-10 px-3 text-sm font-medium text-slate-500 transition hover:text-slate-800"
                >
                  I&apos;m fine here
                </button>
              </div>
            </div>
          </motion.div>
        </motion.div>
      ) : null}
    </AnimatePresence>
  )
}
