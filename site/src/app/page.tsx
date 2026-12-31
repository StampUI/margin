import { Desktop } from "@/components/Desktop";
import { MenuBar } from "@/components/MenuBar";
import { Hero } from "@/components/Hero";
import { Film } from "@/components/Film";
import { Gather } from "@/components/Gather";
import { Story } from "@/components/Story";
import { Resurface } from "@/components/Resurface";
import { Private } from "@/components/Private";
import { Install } from "@/components/Install";
import { Finale } from "@/components/Finale";
import { Waiting } from "@/components/Waiting";
import { Park } from "@/components/Park";
import { QuickAdd } from "@/components/QuickAdd";
import { NextCall } from "@/components/NextCall";
import { Quota } from "@/components/Quota";
import { DayClose } from "@/components/DayClose";
import { JsonLd } from "@/components/JsonLd";
import { appSchema } from "@/lib/schema";

export default function Home() {
  return (
    <Desktop>
      <a href="#main" className="skip">
        Skip to content
      </a>
      <JsonLd data={appSchema} />
      <MenuBar />
      <main id="main" tabIndex={-1} className="outline-none">
        <Hero />
        <Film />
        <Gather />
        <Story />
        <QuickAdd />
        <Resurface />
        <NextCall />
        <Waiting />
        <Quota />
        <Park />
        <Private />
        <DayClose />
        <Install />
      </main>
      <Finale />
    </Desktop>
  );
}
