import { Desktop } from "@/components/Desktop";
import { MenuBar } from "@/components/MenuBar";
import { Hero } from "@/components/Hero";
import { Statements } from "@/components/Statements";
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
        <Statements />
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
