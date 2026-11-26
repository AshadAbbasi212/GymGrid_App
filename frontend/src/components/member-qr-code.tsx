"use client";

import QRCode from "qrcode";
import { useEffect, useState } from "react";

interface MemberQrCodeProps {
  memberId: number;
  gymId: number;
}

export function buildMemberPassCode(memberId: number, gymId: number): string {
  return `GYMGRID:MEMBER:${memberId}:${gymId}`;
}

export function parseMemberPassCode(raw: string): { memberId: number; gymId?: number } | null {
  let candidate = raw.trim();
  if (!candidate) return null;

  // Support QR URLs scanned by mobile camera apps (e.g. https://site.com/gym/attendance?scan=GYMGRID:MEMBER:3:1)
  if (candidate.startsWith("http://") || candidate.startsWith("https://") || candidate.startsWith("/")) {
    try {
      const parsedUrl = new URL(
        candidate.startsWith("/") ? `https://gymgrid.local${candidate}` : candidate
      );
      const nested = parsedUrl.searchParams.get("scan") || parsedUrl.searchParams.get("code");
      if (nested) {
        candidate = nested.trim();
      }
    } catch {
      // Fall through to raw matching
    }
  }

  const match = /^GYMGRID:MEMBER:(\d+)(?::(\d+))?$/i.exec(candidate);
  if (match) {
    return {
      memberId: Number(match[1]),
      gymId: match[2] ? Number(match[2]) : undefined,
    };
  }
  if (/^\d+$/.test(candidate)) {
    return { memberId: Number(candidate) };
  }
  return null;
}

export function MemberQrCode({ memberId, gymId }: MemberQrCodeProps) {
  const code = buildMemberPassCode(memberId, gymId);
  const [dataUrl, setDataUrl] = useState<string | null>(null);

  useEffect(() => {
    let active = true;
    const qrPayload =
      typeof window !== "undefined"
        ? `${window.location.origin}/gym/attendance?scan=${encodeURIComponent(code)}`
        : code;

    QRCode.toDataURL(qrPayload, {
      width: 160,
      margin: 1,
      color: { dark: "#101113", light: "#ffffff" },
    })
      .then((url) => {
        if (active) setDataUrl(url);
      })
      .catch(() => {
        if (active) setDataUrl(null);
      });
    return () => {
      active = false;
    };
  }, [code]);

  return (
    <div className="flex items-center gap-3 rounded-xl border border-white/15 bg-white/5 p-3">
      <div className="flex h-[76px] w-[76px] shrink-0 items-center justify-center rounded-lg bg-white p-1">
        {dataUrl ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={dataUrl} alt={`Pass QR for member #${memberId}`} className="h-full w-full" />
        ) : (
          <span className="font-mono text-[10px] text-[#101113]">#{memberId}</span>
        )}
      </div>
      <div className="min-w-0">
        <p className="font-mono text-[10px] font-semibold uppercase tracking-wider text-[#d9f99d]">
          Front-Desk Check-In Pass
        </p>
        <p className="mt-1 font-mono text-xs text-[#f5f5f2] truncate">{code}</p>
        <p className="mt-0.5 text-[11px] text-[#9c9b94]">
          Scan via webcam, mobile camera, or USB scanner
        </p>
      </div>
    </div>
  );
}
