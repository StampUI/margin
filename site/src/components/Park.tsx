import Link from "next/link";
import { DAILY } from "@/lib/features";
import { Caps, KeyLight } from "./Keys";
import { IArrowRight } from "./panel/icons";
import { ParkScene } from "./ParkScene";

/** Something urgent, halfway through a prompt. Below it, the keys for every day. */
export function Park() {
  return (
    <section id="park" aria-labelledby="park-title" className="relative scroll-mt-[var(--menubar-h)] overflow-hidden bg-ink px-5 pt-16 pb-24 sm:px-10 sm:pt-20 sm:pb-32">
      <div className="relative mx-auto max-w-[1080px] 3xl:max-w-[1280px]">
        <div className="text-center">
          <h2 id="park-title" className="text-balance text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] sm:text-[52px]">
            Hold that thought. <span className="text-white/55">Margin has it.</span>
          </h2>
          <p className="mx-auto mt-5 max-w-[500px] text-balance text-[16px] leading-[1.6] text-white/70">
            Three keys put a half-written prompt aside. The same three bring it back. Your clipboard stays as it was.
          </p>
        </div>
        <div className="mt-10 sm:mt-12">
          <ParkScene />
        </div>
        <KeyLight className="daily">
          <h3 className="sr-only">Shortcuts for every day</h3>
          <ul>
            {DAILY.map((s) => (
              <li key={s.daily}>
                <Caps keys={s.keys[0]} />
                <span>{s.daily}</span>
              </li>
            ))}
          </ul>
          <Link href="/features" className="group inline-flex items-center gap-1.5 text-[14.5px] text-white/75 hover:text-white">
            All features and shortcuts <IArrowRight size={13} className="transition-transform group-hover:translate-x-0.5" />
          </Link>
        </KeyLight>
      </div>
    </section>
  );
}
