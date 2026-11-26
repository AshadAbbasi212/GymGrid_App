"use client";

import jsQR from "jsqr";
import { AlertCircle, Camera, RefreshCw } from "lucide-react";
import { useCallback, useEffect, useRef, useState } from "react";
import { Button } from "@/components/ui/button";
import { Dialog } from "@/components/ui/dialog";

interface QrCameraScannerProps {
  open: boolean;
  onClose: () => void;
  onScan: (decodedText: string) => void;
}

export function QrCameraScanner({ open, onClose, onScan }: QrCameraScannerProps) {
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const rafRef = useRef<number | null>(null);
  const handledRef = useRef(false);

  const [facingMode, setFacingMode] = useState<"environment" | "user">("environment");
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [isStarting, setIsStarting] = useState(false);

  const stopCamera = useCallback(() => {
    if (rafRef.current !== null) {
      cancelAnimationFrame(rafRef.current);
      rafRef.current = null;
    }
    if (streamRef.current) {
      streamRef.current.getTracks().forEach((track) => track.stop());
      streamRef.current = null;
    }
    if (videoRef.current) {
      videoRef.current.srcObject = null;
    }
  }, []);

  useEffect(() => {
    if (!open) {
      stopCamera();
      handledRef.current = false;
      return;
    }

    let cancelled = false;
    handledRef.current = false;

    const startCamera = async () => {
      await Promise.resolve();
      if (cancelled) return;

      if (typeof navigator === "undefined" || !navigator.mediaDevices?.getUserMedia) {
        setErrorMsg(
          "Camera access is unavailable in this browser context. Use HTTPS or localhost to enable live camera scanning."
        );
        return;
      }

      setIsStarting(true);
      setErrorMsg(null);
      stopCamera();

      try {
        const stream = await navigator.mediaDevices.getUserMedia({
          video: {
            facingMode: { ideal: facingMode },
            width: { ideal: 1280 },
            height: { ideal: 720 },
          },
          audio: false,
        });

        if (cancelled) {
          stream.getTracks().forEach((track) => track.stop());
          return;
        }

        streamRef.current = stream;
        const video = videoRef.current;
        if (!video) return;
        video.srcObject = stream;
        await video.play();

        const scanFrame = () => {
          if (cancelled || handledRef.current) return;
          const vid = videoRef.current;
          const canvas = canvasRef.current;
          if (vid && canvas && vid.readyState >= HTMLMediaElement.HAVE_ENOUGH_DATA) {
            const width = vid.videoWidth;
            const height = vid.videoHeight;
            if (width > 0 && height > 0) {
              canvas.width = width;
              canvas.height = height;
              const ctx = canvas.getContext("2d", { willReadFrequently: true });
              if (ctx) {
                ctx.drawImage(vid, 0, 0, width, height);
                const imageData = ctx.getImageData(0, 0, width, height);
                const decoded = jsQR(imageData.data, width, height, {
                  inversionAttempts: "dontInvert",
                });
                if (decoded?.data) {
                  handledRef.current = true;
                  stopCamera();
                  onScan(decoded.data);
                  return;
                }
              }
            }
          }
          rafRef.current = requestAnimationFrame(scanFrame);
        };

        rafRef.current = requestAnimationFrame(scanFrame);
      } catch (err) {
        const name = err instanceof Error ? err.name : "";
        if (name === "NotAllowedError" || name === "PermissionDeniedError") {
          setErrorMsg(
            "Camera permission was denied. Allow camera access in your browser settings and try again."
          );
        } else if (name === "NotFoundError" || name === "DevicesNotFoundError") {
          setErrorMsg("No camera device was detected on this machine.");
        } else {
          setErrorMsg("Unable to start the camera. Check permissions or try another browser.");
        }
      } finally {
        if (!cancelled) {
          setIsStarting(false);
        }
      }
    };

    void startCamera();

    return () => {
      cancelled = true;
      stopCamera();
    };
  }, [open, facingMode, onScan, stopCamera]);

  return (
    <Dialog
      open={open}
      onClose={onClose}
      title="Camera QR Pass Scanner"
      description="Point a mobile rear camera or laptop webcam at the member's digital pass QR code."
      className="max-w-md"
    >
      <div className="space-y-4">
        {errorMsg ? (
          <div className="flex items-start gap-2.5 rounded-xl border border-rose-500/30 bg-rose-500/10 p-4 text-sm text-rose-600 dark:text-rose-400">
            <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
            <span>{errorMsg}</span>
          </div>
        ) : (
          <div className="relative aspect-[4/3] w-full overflow-hidden rounded-xl border border-border bg-black">
            <video
              ref={videoRef}
              playsInline
              muted
              autoPlay
              className="h-full w-full object-cover"
            />
            <div className="pointer-events-none absolute inset-0 flex items-center justify-center">
              <div className="h-44 w-44 rounded-2xl border-2 border-[#d9f99d] shadow-[0_0_0_9999px_rgba(0,0,0,0.35)]" />
            </div>
            {isStarting && (
              <div className="absolute inset-0 flex items-center justify-center bg-black/70 text-xs font-medium text-white">
                Starting camera...
              </div>
            )}
          </div>
        )}

        <canvas ref={canvasRef} className="hidden" />

        <div className="flex items-center justify-between gap-2 border-t border-border pt-3">
          <Button
            type="button"
            variant="outline"
            size="sm"
            onClick={() =>
              setFacingMode((prev) => (prev === "environment" ? "user" : "environment"))
            }
          >
            <RefreshCw className="h-3.5 w-3.5" />
            {facingMode === "environment" ? "Switch to Front Cam" : "Switch to Rear Cam"}
          </Button>
          <Button type="button" variant="ghost" size="sm" onClick={onClose}>
            <Camera className="h-3.5 w-3.5" />
            Close
          </Button>
        </div>
      </div>
    </Dialog>
  );
}
