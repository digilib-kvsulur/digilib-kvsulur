import { forwardRef, useEffect, useImperativeHandle, useRef } from "react";

export type FireworkStyle = "chrysanthemum" | "willow" | "ring" | "starburst";

export interface NewYearFireworksHandle {
  launchBurst: (normX?: number, normY?: number, style?: FireworkStyle) => void;
  launchRocketSalvo: (count?: number) => void;
  launchFinale: () => void;
  launchConfettiRain: (count?: number) => void;
}

interface NewYearFireworksCanvasProps {
  intensity?: "calm" | "celebrate";
  onUserBurst?: () => void;
  className?: string;
}

interface Star {
  x: number;
  y: number;
  r: number;
  phase: number;
  speed: number;
  hue: string;
}

interface ShootingStar {
  x: number;
  y: number;
  vx: number;
  vy: number;
  len: number;
  alpha: number;
  life: number;
  maxLife: number;
}

interface Ember {
  x: number;
  y: number;
  vy: number;
  vx: number;
  r: number;
  alpha: number;
  phase: number;
  color: string;
}

interface Rocket {
  x: number;
  y: number;
  vx: number;
  vy: number;
  targetY: number;
  hue: number;
  style: FireworkStyle;
  trail: Array<{ x: number; y: number }>;
}

interface Particle {
  x: number;
  y: number;
  vx: number;
  vy: number;
  drag: number;
  gravity: number;
  alpha: number;
  decay: number;
  size: number;
  color: string;
  twinkle: boolean;
  crackled: boolean;
  prevX: number;
  prevY: number;
}

interface Confetti {
  x: number;
  y: number;
  vx: number;
  vy: number;
  w: number;
  h: number;
  angle: number;
  spin: number;
  tilt: number;
  tiltSpeed: number;
  color: string;
  alpha: number;
  life: number;
  maxLife: number;
}

const PALETTES: Array<[string, string, string]> = [
  ["#fde047", "#f59e0b", "#fffbeb"], // Champagne gold
  ["#fb7185", "#f43f5e", "#ffe4e6"], // Rose firework
  ["#a78bfa", "#818cf8", "#ede9fe"], // Royal violet
  ["#38bdf8", "#0ea5e9", "#e0f2fe"], // Electric sky
  ["#34d399", "#fbbf24", "#ecfdf5"], // Emerald & gold
  ["#f9a8d4", "#fde047", "#ffffff"], // Blossom gold
];

const CONFETTI_COLORS = [
  "#fde047",
  "#f59e0b",
  "#fff7ed",
  "#fb7185",
  "#c084fc",
  "#60a5fa",
  "#34d399",
];

const STYLES: FireworkStyle[] = ["chrysanthemum", "willow", "ring", "starburst"];

const pick = <T,>(arr: T[]): T => arr[Math.floor(Math.random() * arr.length)];
const rand = (min: number, max: number) => Math.random() * (max - min) + min;

const NewYearFireworksCanvas = forwardRef<NewYearFireworksHandle, NewYearFireworksCanvasProps>(
  function NewYearFireworksCanvas({ intensity = "calm", onUserBurst, className }, ref) {
    const canvasRef = useRef<HTMLCanvasElement | null>(null);
    const intensityRef = useRef(intensity);
    const onUserBurstRef = useRef(onUserBurst);
    const apiRef = useRef<NewYearFireworksHandle>({
      launchBurst: () => undefined,
      launchRocketSalvo: () => undefined,
      launchFinale: () => undefined,
      launchConfettiRain: () => undefined,
    });

    useEffect(() => {
      intensityRef.current = intensity;
    }, [intensity]);

    useEffect(() => {
      onUserBurstRef.current = onUserBurst;
    }, [onUserBurst]);

    useImperativeHandle(ref, () => ({
      launchBurst: (x, y, style) => apiRef.current.launchBurst(x, y, style),
      launchRocketSalvo: (count) => apiRef.current.launchRocketSalvo(count),
      launchFinale: () => apiRef.current.launchFinale(),
      launchConfettiRain: (count) => apiRef.current.launchConfettiRain(count),
    }));

    useEffect(() => {
      const canvas = canvasRef.current;
      if (!canvas) return;
      const ctx = canvas.getContext("2d");
      if (!ctx) return;

      const reducedMotion = window.matchMedia?.("(prefers-reduced-motion: reduce)").matches ?? false;
      let width = window.innerWidth;
      let height = window.innerHeight;
      let dpr = Math.min(window.devicePixelRatio || 1, 2);

      const stars: Star[] = [];
      const shootingStars: ShootingStar[] = [];
      const embers: Ember[] = [];
      const rockets: Rocket[] = [];
      const particles: Particle[] = [];
      const confetti: Confetti[] = [];
      const timers: number[] = [];

      const seedBackdrop = () => {
        stars.length = 0;
        const starCount = Math.min(130, Math.floor((width * height) / 11000));
        for (let i = 0; i < starCount; i++) {
          stars.push({
            x: Math.random() * width,
            y: Math.random() * height,
            r: rand(0.6, 2.1),
            phase: Math.random() * Math.PI * 2,
            speed: rand(0.008, 0.028),
            hue: Math.random() > 0.72 ? "#fde68a" : Math.random() > 0.45 ? "#e0e7ff" : "#ffffff",
          });
        }
        embers.length = 0;
        const emberCount = Math.min(42, Math.floor(width / 32));
        for (let i = 0; i < emberCount; i++) {
          embers.push({
            x: Math.random() * width,
            y: Math.random() * height,
            vy: rand(-0.65, -0.22),
            vx: rand(-0.2, 0.2),
            r: rand(1, 2.6),
            alpha: rand(0.25, 0.75),
            phase: Math.random() * Math.PI * 2,
            color: Math.random() > 0.3 ? "#fde047" : "#fb7185",
          });
        }
      };

      const resize = () => {
        width = window.innerWidth;
        height = window.innerHeight;
        dpr = Math.min(window.devicePixelRatio || 1, 2);
        canvas.width = Math.floor(width * dpr);
        canvas.height = Math.floor(height * dpr);
        canvas.style.width = `${width}px`;
        canvas.style.height = `${height}px`;
        ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
        seedBackdrop();
      };

      resize();
      window.addEventListener("resize", resize);

      const spawnExplosion = (x: number, y: number, style: FireworkStyle = pick(STYLES)) => {
        if (particles.length > 900) return;
        const palette = pick(PALETTES);

        if (style === "ring") {
          const ringCount = 34;
          const speed = rand(3.2, 5.2);
          for (let i = 0; i < ringCount; i++) {
            const angle = (Math.PI * 2 * i) / ringCount;
            particles.push({
              x,
              y,
              prevX: x,
              prevY: y,
              vx: Math.cos(angle) * speed,
              vy: Math.sin(angle) * speed,
              drag: 0.965,
              gravity: 0.045,
              alpha: 1,
              decay: rand(0.012, 0.018),
              size: rand(2, 3.2),
              color: palette[i % 2],
              twinkle: true,
              crackled: true,
            });
          }
          // Inner gold halo
          for (let i = 0; i < 18; i++) {
            const angle = (Math.PI * 2 * i) / 18;
            particles.push({
              x,
              y,
              prevX: x,
              prevY: y,
              vx: Math.cos(angle) * (speed * 0.52),
              vy: Math.sin(angle) * (speed * 0.52),
              drag: 0.96,
              gravity: 0.04,
              alpha: 1,
              decay: rand(0.015, 0.022),
              size: rand(1.6, 2.5),
              color: palette[2],
              twinkle: true,
              crackled: true,
            });
          }
          return;
        }

        const isWillow = style === "willow";
        const isStar = style === "starburst";
        const count = isWillow ? 52 : isStar ? 42 : 58;
        for (let i = 0; i < count; i++) {
          const angle = Math.random() * Math.PI * 2;
          const speed = isWillow ? rand(1.6, 4.8) : rand(2.2, 7.2);
          const color = isWillow ? (i % 3 === 0 ? "#fffbeb" : i % 2 === 0 ? "#fde047" : "#f59e0b") : pick(palette);
          particles.push({
            x,
            y,
            prevX: x,
            prevY: y,
            vx: Math.cos(angle) * speed,
            vy: Math.sin(angle) * speed,
            drag: isWillow ? 0.955 : 0.968,
            gravity: isWillow ? 0.095 : 0.068,
            alpha: 1,
            decay: isWillow ? rand(0.007, 0.012) : rand(0.011, 0.02),
            size: isWillow ? rand(1.8, 3) : rand(1.9, 3.6),
            color,
            twinkle: Math.random() > 0.45,
            crackled: !isStar,
          });
        }
      };

      const spawnRocket = (normX?: number, targetNormY?: number, style?: FireworkStyle) => {
        if (reducedMotion || rockets.length > 14) return;
        const startX = (normX ?? rand(0.12, 0.88)) * width;
        const targetY = (targetNormY ?? rand(0.14, 0.44)) * height;
        const dist = Math.max(120, height - targetY);
        const speed = Math.sqrt(2 * 0.12 * dist) * rand(0.95, 1.06);
        rockets.push({
          x: startX,
          y: height + 10,
          vx: rand(-1.3, 1.3),
          vy: -speed,
          targetY,
          hue: rand(0, 360),
          style: style ?? pick(STYLES),
          trail: [],
        });
      };

      const spawnConfetti = (count = 75) => {
        if (reducedMotion) return;
        const safeCount = Math.min(count, Math.max(0, 220 - confetti.length));
        for (let i = 0; i < safeCount; i++) {
          const fromCenter = Math.random() > 0.35;
          confetti.push({
            x: fromCenter ? width * 0.5 + rand(-width * 0.22, width * 0.22) : rand(0, width),
            y: fromCenter ? height * 0.42 + rand(-30, 30) : rand(-60, -10),
            vx: fromCenter ? rand(-7.5, 7.5) : rand(-2.2, 2.2),
            vy: fromCenter ? rand(-9.5, -2.5) : rand(1.6, 4.2),
            w: rand(6, 12),
            h: rand(3.5, 7),
            angle: rand(0, Math.PI * 2),
            spin: rand(-0.22, 0.22),
            tilt: rand(0, Math.PI * 2),
            tiltSpeed: rand(0.08, 0.22),
            color: pick(CONFETTI_COLORS),
            alpha: 1,
            life: 0,
            maxLife: rand(180, 310),
          });
        }
      };

      const spawnShootingStar = () => {
        if (reducedMotion || shootingStars.length > 2) return;
        shootingStars.push({
          x: rand(0, width * 0.65),
          y: rand(0, height * 0.32),
          vx: rand(9, 15),
          vy: rand(4, 7.5),
          len: rand(70, 130),
          alpha: 0.9,
          life: 0,
          maxLife: rand(26, 42),
        });
      };

      apiRef.current = {
        launchBurst: (normX, normY, style) => {
          if (reducedMotion) return;
          const x = (normX ?? rand(0.18, 0.82)) * width;
          const y = (normY ?? rand(0.15, 0.46)) * height;
          spawnExplosion(x, y, style);
        },
        launchRocketSalvo: (count = 5) => {
          for (let i = 0; i < count; i++) {
            const id = window.setTimeout(() => {
              spawnRocket((i + 0.5) / count + rand(-0.06, 0.06), rand(0.14, 0.36));
            }, i * 130);
            timers.push(id);
          }
        },
        launchFinale: () => {
          if (reducedMotion) return;
          // Immediate hero burst pair + ring around center
          spawnExplosion(width * 0.28, height * 0.28, "chrysanthemum");
          spawnExplosion(width * 0.72, height * 0.26, "willow");
          spawnConfetti(105);

          const beats: Array<[number, () => void]> = [
            [180, () => spawnExplosion(width * 0.5, height * 0.2, "ring")],
            [360, () => spawnExplosion(width * 0.18, height * 0.36, "starburst")],
            [480, () => spawnExplosion(width * 0.82, height * 0.34, "chrysanthemum")],
            [680, () => {
              spawnRocket(0.35, 0.22, "willow");
              spawnRocket(0.65, 0.2, "ring");
            }],
            [980, () => spawnExplosion(width * 0.5, height * 0.27, "willow")],
            [1320, () => {
              spawnRocket(0.22, 0.24, "starburst");
              spawnRocket(0.78, 0.24, "chrysanthemum");
            }],
            [1680, () => spawnConfetti(60)],
          ];
          for (const [delay, fn] of beats) {
            timers.push(window.setTimeout(fn, delay));
          }
        },
        launchConfettiRain: (count = 80) => spawnConfetti(count),
      };

      let frameId = 0;
      let tick = 0;

      const drawReducedStatic = () => {
        ctx.clearRect(0, 0, width, height);
        for (const s of stars) {
          ctx.globalAlpha = 0.55;
          ctx.fillStyle = s.hue;
          ctx.beginPath();
          ctx.arc(s.x, s.y, s.r, 0, Math.PI * 2);
          ctx.fill();
        }
        ctx.globalAlpha = 1;
      };

      const render = () => {
        tick++;
        ctx.clearRect(0, 0, width, height);

        // Stars
        for (const s of stars) {
          s.phase += s.speed;
          const twinkle = 0.32 + 0.68 * ((Math.sin(s.phase) + 1) * 0.5);
          ctx.globalAlpha = twinkle;
          ctx.fillStyle = s.hue;
          ctx.beginPath();
          ctx.arc(s.x, s.y, s.r, 0, Math.PI * 2);
          ctx.fill();
        }

        // Shooting stars
        for (let i = shootingStars.length - 1; i >= 0; i--) {
          const st = shootingStars[i];
          st.x += st.vx;
          st.y += st.vy;
          st.life++;
          const progress = st.life / st.maxLife;
          const alpha = Math.sin(progress * Math.PI) * st.alpha;
          const grad = ctx.createLinearGradient(st.x, st.y, st.x - st.len * 0.85, st.y - st.len * 0.42);
          grad.addColorStop(0, `rgba(255, 251, 235, ${alpha})`);
          grad.addColorStop(1, "rgba(255, 251, 235, 0)");
          ctx.strokeStyle = grad;
          ctx.lineWidth = 2;
          ctx.globalAlpha = 1;
          ctx.beginPath();
          ctx.moveTo(st.x, st.y);
          ctx.lineTo(st.x - st.len * 0.85, st.y - st.len * 0.42);
          ctx.stroke();
          if (st.life >= st.maxLife) shootingStars.splice(i, 1);
        }

        // Rising golden embers
        for (const e of embers) {
          e.phase += 0.025;
          e.x += e.vx + Math.sin(e.phase) * 0.25;
          e.y += e.vy;
          if (e.y < -12) {
            e.y = height + 12;
            e.x = Math.random() * width;
          }
          ctx.globalAlpha = e.alpha * (0.65 + 0.35 * Math.sin(e.phase * 1.4));
          ctx.fillStyle = e.color;
          ctx.beginPath();
          ctx.arc(e.x, e.y, e.r, 0, Math.PI * 2);
          ctx.fill();
        }

        // Ambient auto-launch pacing
        const isCelebrate = intensityRef.current === "celebrate";
        if (tick % (isCelebrate ? 38 : 115) === 0) {
          spawnRocket();
        }
        if (tick % 240 === 90) {
          spawnShootingStar();
        }

        // Rockets
        ctx.globalCompositeOperation = "lighter";
        for (let i = rockets.length - 1; i >= 0; i--) {
          const r = rockets[i];
          r.trail.push({ x: r.x, y: r.y });
          if (r.trail.length > 10) r.trail.shift();
          r.x += r.vx;
          r.y += r.vy;
          r.vy += 0.12;

          for (let t = 0; t < r.trail.length; t++) {
            const pt = r.trail[t];
            const ratio = t / r.trail.length;
            ctx.globalAlpha = ratio * 0.72;
            ctx.fillStyle = "#fde68a";
            ctx.beginPath();
            ctx.arc(pt.x, pt.y, 1.2 + ratio * 1.8, 0, Math.PI * 2);
            ctx.fill();
          }

          ctx.globalAlpha = 1;
          ctx.fillStyle = "#fffbeb";
          ctx.beginPath();
          ctx.arc(r.x, r.y, 2.8, 0, Math.PI * 2);
          ctx.fill();

          if (r.vy >= -1.2 || r.y <= r.targetY) {
            spawnExplosion(r.x, r.y, r.style);
            rockets.splice(i, 1);
          }
        }

        // Firework particles
        for (let i = particles.length - 1; i >= 0; i--) {
          const p = particles[i];
          p.prevX = p.x;
          p.prevY = p.y;
          p.vx *= p.drag;
          p.vy = p.vy * p.drag + p.gravity;
          p.x += p.vx;
          p.y += p.vy;
          p.alpha -= p.decay;

          if (!p.crackled && p.alpha < 0.38 && Math.random() < 0.25) {
            p.crackled = true;
            for (let c = 0; c < 3; c++) {
              const ca = Math.random() * Math.PI * 2;
              const cs = rand(0.8, 2.2);
              particles.push({
                x: p.x,
                y: p.y,
                prevX: p.x,
                prevY: p.y,
                vx: Math.cos(ca) * cs,
                vy: Math.sin(ca) * cs,
                drag: 0.94,
                gravity: 0.05,
                alpha: 0.9,
                decay: rand(0.032, 0.048),
                size: 1.6,
                color: "#fffbeb",
                twinkle: true,
                crackled: true,
              });
            }
          }

          if (p.alpha <= 0.02) {
            particles.splice(i, 1);
            continue;
          }

          const flick = p.twinkle ? 0.55 + Math.random() * 0.45 : 1;
          ctx.globalAlpha = Math.max(0, p.alpha * flick);
          ctx.strokeStyle = p.color;
          ctx.lineWidth = p.size;
          ctx.lineCap = "round";
          ctx.beginPath();
          ctx.moveTo(p.prevX, p.prevY);
          ctx.lineTo(p.x, p.y);
          ctx.stroke();
        }

        // Confetti ribbons
        ctx.globalCompositeOperation = "source-over";
        for (let i = confetti.length - 1; i >= 0; i--) {
          const c = confetti[i];
          c.life++;
          c.vx *= 0.992;
          c.vy = Math.min(4.8, c.vy + 0.085);
          c.x += c.vx + Math.sin(c.tilt) * 0.65;
          c.y += c.vy;
          c.angle += c.spin;
          c.tilt += c.tiltSpeed;

          const fade = c.life > c.maxLife * 0.72 ? 1 - (c.life - c.maxLife * 0.72) / (c.maxLife * 0.28) : 1;
          ctx.save();
          ctx.translate(c.x, c.y);
          ctx.rotate(c.angle);
          ctx.scale(Math.cos(c.tilt), 1);
          ctx.globalAlpha = Math.max(0, fade * c.alpha);
          ctx.fillStyle = c.color;
          ctx.fillRect(-c.w / 2, -c.h / 2, c.w, c.h);
          ctx.restore();

          if (c.life >= c.maxLife || c.y > height + 30) {
            confetti.splice(i, 1);
          }
        }

        ctx.globalAlpha = 1;
        frameId = window.requestAnimationFrame(render);
      };

      if (reducedMotion) {
        drawReducedStatic();
      } else {
        // Welcome sparkle on mount
        timers.push(window.setTimeout(() => spawnRocket(0.22, 0.25, "willow"), 220));
        timers.push(window.setTimeout(() => spawnRocket(0.78, 0.22, "ring"), 520));
        frameId = window.requestAnimationFrame(render);
      }

      const handlePointer = (e: PointerEvent) => {
        if (reducedMotion) return;
        const rect = canvas.getBoundingClientRect();
        const x = e.clientX - rect.left;
        const y = e.clientY - rect.top;
        spawnExplosion(x, y);
        onUserBurstRef.current?.();
      };

      canvas.addEventListener("pointerdown", handlePointer);

      return () => {
        window.cancelAnimationFrame(frameId);
        timers.forEach((id) => window.clearTimeout(id));
        window.removeEventListener("resize", resize);
        canvas.removeEventListener("pointerdown", handlePointer);
      };
    }, []);

    return (
      <canvas
        ref={canvasRef}
        className={className}
        aria-hidden="true"
      />
    );
  }
);

export default NewYearFireworksCanvas;
