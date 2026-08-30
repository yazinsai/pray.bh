"use client"

import dynamic from "next/dynamic"

export const NativeAppInviteLoader = dynamic(
  () => import("@/components/native-app-invite").then((mod) => ({ default: mod.NativeAppInvite })),
  { ssr: false }
)
