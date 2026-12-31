"use client";

import { useEffect, useRef, useState } from "react";

const VERT = `attribute vec2 p; void main(){ gl_Position = vec4(p, 0.0, 1.0); }`;

// Deep blue water light seen from above: domain warped noise, foam ridges near the top,
// dissolving into near black. Grain is a CSS overlay so this can render at low resolution.
const FRAG = `
precision mediump float;
uniform vec2 r;
uniform float t;

float h(vec2 p){ p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n(vec2 p){
  vec2 i = floor(p), f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(mix(h(i), h(i + vec2(1, 0)), u.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p){
  float v = 0.0, a = 0.5;
  mat2 m = mat2(1.6, 1.2, -1.2, 1.6);
  for (int i = 0; i < 5; i++) { v += a * n(p); p = m * p; a *= 0.5; }
  return v;
}
void main(){
  vec2 uv = gl_FragCoord.xy / r;
  float aspect = r.x / r.y;
  vec2 p = vec2(uv.x * aspect, uv.y * 1.35) * 1.45;
  float s = t * 0.03;
  vec2 q = vec2(fbm(p + vec2(0.0, s)), fbm(p + vec2(5.2, 1.3) - s * 0.7));
  vec2 w = vec2(fbm(p + 1.9 * q + vec2(1.7, 9.2) + s * 1.2), fbm(p + 1.9 * q + vec2(8.3, 2.8) - s));
  float f = fbm(p + 1.7 * w);

  vec3 deep = vec3(0.030, 0.082, 0.160);
  vec3 mid  = vec3(0.120, 0.290, 0.480);
  vec3 lite = vec3(0.560, 0.740, 0.900);
  float top = smoothstep(0.35, 1.05, uv.y);

  // broad light from above, like the surface seen from under water
  vec3 col = mix(deep, mid, smoothstep(0.2, 0.8, f) * 0.75 + top * 0.35);
  float ridge = pow(1.0 - abs(2.0 * f - 1.0), 7.0);
  col = mix(col, lite, clamp(ridge * top * top * 1.25, 0.0, 0.85));
  col += lite * smoothstep(0.55, 0.95, f) * top * 0.18;
  float sun = exp(-pow((uv.x - 0.62) * 1.3, 2.0) - pow((uv.y - 1.05) * 2.2, 2.0));
  col += vec3(0.30, 0.45, 0.62) * sun * 0.35;

  // quieter band behind the headline
  float bx = aspect > 1.25 ? 0.3 : 0.5;
  float band = exp(-pow((uv.y - 0.55) * 3.0, 2.0)) * exp(-pow((uv.x - bx) * 1.5, 2.0));
  col *= 1.0 - 0.22 * band;

  // settle into one flat blue (--seam in globals.css); the next section starts from exactly this colour
  float fade = smoothstep(0.02, 0.5, uv.y);
  col = mix(vec3(0.0431, 0.0941, 0.1608), col, fade);
  gl_FragColor = vec4(col, 1.0);
}`;

/** Full-bleed WebGL scene. Paused off screen, one still frame for reduced motion, CSS gradient if WebGL is missing. */
export function Shader({ className = "" }: { className?: string }) {
  const ref = useRef<HTMLCanvasElement>(null);
  const [ready, setReady] = useState(false);

  useEffect(() => {
    const canvas = ref.current;
    if (!canvas) return;
    const gl = canvas.getContext("webgl", { antialias: false, alpha: false, powerPreference: "low-power", preserveDrawingBuffer: false });
    if (!gl) return;

    const compile = (type: number, src: string) => {
      const sh = gl.createShader(type)!;
      gl.shaderSource(sh, src);
      gl.compileShader(sh);
      return gl.getShaderParameter(sh, gl.COMPILE_STATUS) ? sh : null;
    };
    const vs = compile(gl.VERTEX_SHADER, VERT);
    const fs = compile(gl.FRAGMENT_SHADER, FRAG);
    if (!vs || !fs) return;
    const prog = gl.createProgram()!;
    gl.attachShader(prog, vs);
    gl.attachShader(prog, fs);
    gl.linkProgram(prog);
    if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) return;
    gl.useProgram(prog);
    const buf = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, buf);
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
    const loc = gl.getAttribLocation(prog, "p");
    gl.enableVertexAttribArray(loc);
    gl.vertexAttribPointer(loc, 2, gl.FLOAT, false, 0, 0);
    const uR = gl.getUniformLocation(prog, "r");
    const uT = gl.getUniformLocation(prog, "t");

    const reduce = window.matchMedia("(prefers-reduced-motion: reduce)");
    // The scene is soft, so it renders at a fraction of the screen. DPR is capped at 1.5.
    const scale = Math.min(window.devicePixelRatio || 1, 1.5) * 0.5;
    const resize = () => {
      const w = Math.max(1, Math.round(canvas.clientWidth * scale));
      const hh = Math.max(1, Math.round(canvas.clientHeight * scale));
      if (canvas.width !== w || canvas.height !== hh) {
        canvas.width = w;
        canvas.height = hh;
        gl.viewport(0, 0, w, hh);
      }
    };
    const start = performance.now() - 40_000;
    let raf = 0;
    let visible = true;
    const draw = (now: number) => {
      resize();
      gl.uniform2f(uR, canvas.width, canvas.height);
      gl.uniform1f(uT, reduce.matches ? 40 : (now - start) / 1000);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
    };
    const loop = (now: number) => {
      draw(now);
      raf = visible && !reduce.matches && !document.hidden ? requestAnimationFrame(loop) : 0;
    };
    const kick = () => {
      if (!raf && visible && !document.hidden) raf = requestAnimationFrame(loop);
    };
    draw(performance.now());
    setReady(true);
    kick();

    const io = new IntersectionObserver(([e]) => {
      visible = e.isIntersecting;
      if (visible) kick();
    });
    io.observe(canvas);
    const ro = new ResizeObserver(() => {
      if (!raf) draw(performance.now());
    });
    ro.observe(canvas);
    document.addEventListener("visibilitychange", kick);
    reduce.addEventListener("change", kick);
    return () => {
      cancelAnimationFrame(raf);
      io.disconnect();
      ro.disconnect();
      document.removeEventListener("visibilitychange", kick);
      reduce.removeEventListener("change", kick);
    };
  }, []);

  return (
    <canvas
      ref={ref}
      aria-hidden
      className={`transition-opacity duration-[1200ms] ${ready ? "opacity-100" : "opacity-0"} ${className}`}
      style={{ width: "100%", height: "100%", display: "block" }}
    />
  );
}

/** What shows before WebGL starts, or instead of it. */
export const sceneFallback =
  "radial-gradient(120% 70% at 50% 0%, #3d6b98 0%, #1b3b60 38%, #0b1a2c 70%, #0b1829 98%)";
