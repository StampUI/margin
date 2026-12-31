import Link from "next/link";
import { IArrowRight } from "./panel/icons";
import { ParkScene } from "./ParkScene";

/** Something urgent, halfway through a prompt. */
export function Park() {
  return (
    <section id="park" aria-labelledby="park-title" className="relative scroll-mt-0 flex min-h-svh items-center overflow-hidden bg-ink px-5 pt-[calc(var(--menubar-h)+24px)] pb-8 sm:px-10">
      <div className="relative mx-auto w-full max-w-[1080px] 3xl:max-w-[1280px]">
        <div className="text-center">
          <h2 id="park-title" className="text-balance text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] sm:text-[52px]">
            Hold that thought. <span className="text-white/55">Margin has it.</span>
          </h2>
          <p className="mx-auto mt-5 max-w-[500px] text-balance text-[16px] leading-[1.6] text-white/70">
            Three keys put your text aside, and the same three bring it back.
          </p>
        </div>
        <div className="mt-8 sm:mt-10">
          <ParkScene />
        </div>
        <p className="park-more mt-8 text-center">
          <Link href="/features" className="group inline-flex items-center gap-1.5 text-[14.5px] text-white/70 hover:text-white">
            All features and shortcuts <IArrowRight size={13} className="transition-transform group-hover:translate-x-0.5" />
          </Link>
        </p>
      </div>
    </section>
  );
}
