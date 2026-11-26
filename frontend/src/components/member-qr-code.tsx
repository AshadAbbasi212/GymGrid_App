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
  const trimmed = raw.trim();
  const match = /^GYMGRID:MEMBER:(\d+)(?::(\d+))?$/i.exec(trimmed);
  if (match) {
    return {
      memberId: Number(match[1]),
      gymId: match[2] ? Number(match[2]) : undefined,
    };
  }
  if (/^\d+$/.test(trimmed)) {
    return { memberId: Number(trimmed) };
  }
  return null;
}

export function MemberQrCode({ memberId, gymId }: MemberQrCodeProps) {
  const code = buildMemberPassCode(memberId, gymId);
  const [dataUrl, setDataUrl] = useState<string | null>(null);

  useEffect(() => {
    let active = true;
    QRCode.toDataURL(code, {
      width: 140,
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
      <div className="flex h-[72px] w-[72px] shrink-0 items-center justify-center rounded-lg bg-white p-1">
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
          Scan QR or share code at reception
        </p>
      </div>
    </div>
  );
}
