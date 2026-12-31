"use client";

import { useRef, useState } from "react";

/** The 22 second film. Nothing loads until it is asked for; one click plays it with sound, then the browser's own controls take over. */
export function Film() {
  const video = useRef<HTMLVideoElement>(null);
  const [on, setOn] = useState(false);
  const play = () => {
    setOn(true);
    video.current?.play().catch(() => {});
    video.current?.focus({ preventScroll: true });
  };
  return (
    <section id="film" aria-labelledby="film-title" className="film relative isolate bg-ink px-5 pt-[calc(var(--menubar-h)+40px)] pb-24 sm:px-10 sm:pb-32">
      <h2 id="film-title" className="text-center text-[34px] leading-[1.08] font-semibold tracking-[-0.03em] text-balance sm:text-[52px] 3xl:text-[60px]">
        Margin in 22 seconds. <span className="text-white/55">Sound on.</span>
      </h2>
      <div className="film-frame relative mx-auto mt-10 sm:mt-12">
        <video
          ref={video}
          controls={on}
          playsInline
          preload="none"
          poster="/film/poster.jpg"
          width={1920}
          height={1080}
          tabIndex={on ? 0 : -1}
          aria-label="Margin, the film"
          onPlay={() => setOn(true)}
          onEnded={(e) => {
            if (document.fullscreenElement) return;
            setOn(false);
            e.currentTarget.load();
          }}
          className="block aspect-video h-auto w-full"
        >
          <source src="/film/margin-720.mp4" type="video/mp4" media="(max-width: 700px)" />
          <source src="/film/margin.mp4" type="video/mp4" />
          <track kind="captions" src="/film/margin.vtt" srcLang="en" label="English" />
        </video>
        {!on && (
          <button type="button" onClick={play} aria-label="Play the film, 22 seconds, with sound" className="group absolute inset-0 grid place-items-center">
            <span className="film-play grid size-[72px] place-items-center rounded-full transition-transform duration-300 group-hover:scale-[1.06] group-active:scale-[.97] sm:size-[92px]">
              <svg viewBox="0 0 24 24" className="ml-[3px] size-7 sm:size-9" fill="currentColor" aria-hidden>
                <path d="M7 4.9c0-1 1.1-1.6 2-1.1l10.6 6.4c.9.5.9 1.8 0 2.3L9 20.2c-.9.5-2-.1-2-1.1z" />
              </svg>
            </span>
          </button>
        )}
      </div>
    </section>
  );
}
