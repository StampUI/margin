import { Desktop } from "@/components/Desktop";
import { MenuBar } from "@/components/MenuBar";
import { Hero } from "@/components/Hero";
import { Gather } from "@/components/Gather";
import { Story } from "@/components/Story";
import { Resurface } from "@/components/Resurface";
import { Private } from "@/components/Private";
import { Install } from "@/components/Install";
import { Finale } from "@/components/Finale";
import { Waiting } from "@/components/Waiting";

export default function Home() {
  return (
    <Desktop>
      <MenuBar />
      <main>
        <Hero />
        <Gather />
        <Story />
        <Resurface />
        <Waiting />
        <Private />
        <Install />
      </main>
      <Finale />
    </Desktop>
  );
}
