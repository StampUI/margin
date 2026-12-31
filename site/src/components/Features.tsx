import Link from "next/link";
import { DAILY, GROUPS, OPEN, PERMISSIONS, PHRASES, SMALL, type Moment } from "@/lib/features";
import { Scene, ShortcutList } from "./FeaturePieces";
import { Caps, KeyLight } from "./Keys";
import { IChevron } from "./panel/icons";

/** Where the picture stands. The others have it in the middle, under the words. */
const SIDE: Record<string, "left" | "right"> = { capture: "right", remember: "left", agents: "right", privacy: "left" };

/** One thing per screen, shown and hardly told. What is left goes into a short list, eight keys and three folds. */
export function Features() {
  return (
    <div className="features">
      <Shown id="open" moment={OPEN} first />
      {GROUPS.map((g) => g.moment && <Shown key={g.id} id={g.id} moment={g.moment} />)}

      <section aria-labelledby="small-title" className="features-more">
        <h2 id="small-title">Small things, too</h2>
        <dl className="features-small">
          {SMALL.map((s) => (
            <div key={s.name} id={s.id}>
              <dt>{s.href ? <Link href={s.href}>{s.name}</Link> : s.name}</dt>
              <dd>{s.text}</dd>
            </div>
          ))}
        </dl>
      </section>

      <KeyLight>
        <section id="shortcuts" aria-labelledby="shortcuts-title" className="features-more">
          <h2 id="shortcuts-title">Keys for every day</h2>
          <div className="daily">
            <ul>
              {DAILY.map((s) => <li key={s.daily}><Caps keys={s.keys[0]} /><span>{s.daily}</span></li>)}
            </ul>
          </div>
        </section>
        <div className="folds">
          <Fold title="All shortcuts" id="all-shortcuts">
            <p className="fold-note">The keys that open the panel and the keys that park text can be changed or turned off in settings.</p>
            <ShortcutList />
          </Fold>
          <Fold title="What you can type" id="phrases">
            <p className="fold-note">In the task field, or in the Reminders list on your phone. The day goes at the end of the line.</p>
            <dl className="keylist phrases">
              {PHRASES.map((p) => (
                <div key={p.get}>
                  <dt>{p.type.map((t) => <code key={t}>{t}</code>)}</dt>
                  <dd>{p.get}</dd>
                </div>
              ))}
            </dl>
          </Fold>
          <Fold title="What macOS will ask for" id="permissions">
            <p className="fold-note">None is needed to start. macOS asks for each one on its own.</p>
            <dl className="keylist permissions">
              {Object.entries(PERMISSIONS).map(([name, why]) => (
                <div key={name}><dt>{name}</dt><dd>{why[0].toUpperCase() + why.slice(1)}</dd></div>
              ))}
            </dl>
          </Fold>
        </div>
      </KeyLight>
    </div>
  );
}

function Shown({ id, moment, first }: { id: string; moment: Moment; first?: boolean }) {
  const Title = first ? "h1" : "h2";
  return (
    <section id={id} aria-labelledby={`${id}-title`} className="moment" data-side={SIDE[id]} data-first={first || undefined}>
      <div className="moment-words">
        <Title id={`${id}-title`}>{moment.title}</Title>
        <p>{moment.line}</p>
      </div>
      <Scene id={id} />
    </section>
  );
}

/** The id sits inside, so a link to it opens the fold. */
function Fold({ title, id, children }: { title: string; id: string; children: React.ReactNode }) {
  return (
    <details>
      <summary>{title}<IChevron size={16} /></summary>
      <div id={id} className="fold-body">{children}</div>
    </details>
  );
}
