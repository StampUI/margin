"use client";

import { useEffect, useRef, useState } from "react";
import { createPortal } from "react-dom";
import type { MotionValue } from "motion/react";
import type { Laptop } from "./scene";
import { MacScreen } from "./Screen";

const REST = { yaw: -0.27, pitch: 0.2 };
const clamp = (v: number, a: number, b: number) => Math.min(b, Math.max(a, v));

/** A laptop to hold and turn. Its lid follows `open`, and its screen is a live page. */
export function Mac({ open, still, wallpaper }: { open: MotionValue<number>; still: boolean; wallpaper: string }) {
  const host = useRef<HTMLDivElement>(null);
  const stage = useRef<HTMLDivElement>(null);
  const [page, setPage] = useState<HTMLDivElement | null>(null);
  const [flat, setFlat] = useState(false);
  const [awake, setAwake] = useState(false);
  const [touched, setTouched] = useState(false);

  useEffect(() => {
    const box = host.current, into = stage.current;
    if (!box || !into) return;
    let mac: Laptop | null = null, frame = 0, gone = false, near = false;
    const now = { yaw: still ? REST.yaw : REST.yaw - 0.5, pitch: REST.pitch, open: 0 }, want = { ...REST }, spin = { yaw: 0, pitch: 0 };
    let drag: { id: number; x: number; y: number; moved: boolean } | null = null, idle = 0, last = 0;

    // Draws only while something moves.
    const step = (t: number) => {
      frame = 0;
      const dt = Math.min(0.05, last ? (t - last) / 1000 : 0.016);
      last = t;
      const follow = 1 - Math.exp(-dt * (drag?.moved ? 28 : 7)), lid = still ? 1 : open.get();
      if (!drag) {
        want.yaw += spin.yaw * dt; want.pitch = clamp(want.pitch + spin.pitch * dt, -0.05, 0.95);
        spin.yaw *= Math.exp(-dt * 3); spin.pitch *= Math.exp(-dt * 5);
      }
      now.yaw += (want.yaw - now.yaw) * follow; now.pitch += (want.pitch - now.pitch) * follow;
      now.open += (lid - now.open) * (still ? 1 : 1 - Math.exp(-dt * 9));
      mac?.set(now.yaw, now.pitch, now.open);
      if (now.open > 0.8) setAwake(true);
      const rest = Math.abs(want.yaw - now.yaw) + Math.abs(want.pitch - now.pitch) + Math.abs(lid - now.open) + Math.abs(spin.yaw) * 0.1;
      if (rest > 0.0006 && near) wake(); else last = 0;
    };
    const wake = () => { if (!frame && mac) frame = requestAnimationFrame(step); };

    const start = async () => {
      const el = document.createElement("div");
      el.className = "mac-page";
      try {
        const { laptop } = await import("./scene");
        if (gone) return;
        mac = laptop(into, el);
        setPage(el);
        wake();
      } catch {
        if (!gone) { setFlat(true); setAwake(true); }
      }
    };
    let started = false;
    const io = new IntersectionObserver(([e]) => {
      near = e.isIntersecting;
      if (near && !started) { started = true; void start(); }
      if (near) wake();
    }, { rootMargin: "60% 0px" });
    io.observe(box);
    const ro = new ResizeObserver(() => mac?.size());
    ro.observe(box);
    const off = open.on("change", wake);

    const settle = () => {
      clearTimeout(idle);
      // Left alone, it turns its screen back to the reader, the short way round.
      idle = window.setTimeout(() => { want.yaw = REST.yaw + Math.round((want.yaw - REST.yaw) / (Math.PI * 2)) * Math.PI * 2; want.pitch = REST.pitch; spin.yaw = spin.pitch = 0; wake(); }, 7000);
    };
    const down = (e: PointerEvent) => {
      if (e.button || (e.target as Element).closest("input, textarea")) return;
      drag = { id: e.pointerId, x: e.clientX, y: e.clientY, moved: false };
      clearTimeout(idle);
    };
    const move = (e: PointerEvent) => {
      if (!drag || e.pointerId !== drag.id) return;
      const dx = e.clientX - drag.x, dy = e.clientY - drag.y;
      if (!drag.moved) {
        if (Math.hypot(dx, dy) < 6) return;
        drag.moved = true; box.setPointerCapture(e.pointerId); setTouched(true); spin.yaw = spin.pitch = 0;
      }
      const k = 5.2 / Math.max(480, box.clientWidth);
      want.yaw += dx * k; want.pitch = clamp(want.pitch + dy * k * 0.8, -0.05, 0.95);
      spin.yaw = still ? 0 : spin.yaw * 0.6 + dx * k * 60 * 0.4 * 0.5; spin.pitch = 0;
      drag.x = e.clientX; drag.y = e.clientY;
      wake();
    };
    const up = (e: PointerEvent) => {
      if (!drag || e.pointerId !== drag.id) return;
      // Turning the laptop must not press what happened to be under the pointer.
      if (drag.moved) {
        const stop = (c: Event) => { c.stopPropagation(); c.preventDefault(); };
        box.addEventListener("click", stop, { capture: true });
        setTimeout(() => box.removeEventListener("click", stop, { capture: true }), 0);
      }
      drag = null;
      settle(); wake();
    };
    const key = (e: KeyboardEvent) => {
      if (e.target !== box) return;
      const d = ({ ArrowLeft: [-0.2, 0], ArrowRight: [0.2, 0], ArrowUp: [0, -0.1], ArrowDown: [0, 0.1] } as Record<string, number[]>)[e.key];
      if (!d) return;
      e.preventDefault(); setTouched(true);
      want.yaw += d[0]; want.pitch = clamp(want.pitch + d[1], -0.05, 0.95);
      settle(); wake();
    };
    box.addEventListener("pointerdown", down); box.addEventListener("pointermove", move); box.addEventListener("pointerup", up); box.addEventListener("pointercancel", up); box.addEventListener("keydown", key);
    return () => {
      gone = true; cancelAnimationFrame(frame); clearTimeout(idle); io.disconnect(); ro.disconnect(); off(); mac?.dispose();
      box.removeEventListener("pointerdown", down); box.removeEventListener("pointermove", move); box.removeEventListener("pointerup", up); box.removeEventListener("pointercancel", up); box.removeEventListener("keydown", key);
    };
  }, [open, still]);

  return (
    <div ref={host} className="mac" tabIndex={0} role="group" aria-label="A laptop running Margin. Drag it or use the arrow keys to turn it.">
      <div className="mac-shadow" />
      <div ref={stage} className="absolute -inset-[18%]" />
      {page && createPortal(<MacScreen awake={awake} wallpaper={wallpaper} />, page)}
      {flat && <Flat host={host}><MacScreen awake wallpaper={wallpaper} /></Flat>}
      {!flat && <p className="mac-hint" style={{ opacity: touched || !awake ? 0 : 1 }}>Drag to turn it. Click its clock.</p>}
    </div>
  );
}

/** Without WebGL: the same live screen, lying flat. */
function Flat({ host, children }: { host: React.RefObject<HTMLDivElement | null>; children: React.ReactNode }) {
  const [scale, setScale] = useState(0.5);
  useEffect(() => {
    const el = host.current;
    if (!el) return;
    const fit = () => setScale(Math.min((el.clientWidth * 0.92) / 1268, el.clientHeight / 833));
    fit();
    const ro = new ResizeObserver(fit);
    ro.observe(el);
    return () => ro.disconnect();
  }, [host]);
  return <div className="mac-flat" style={{ transform: `scale(${scale}) translateX(-50%)` }}><div className="mac-page relative">{children}</div></div>;
}
