import { Desktop } from "@/components/Desktop";
import { MenuBar } from "@/components/MenuBar";
import { Hero } from "@/components/Hero";
import { Statements } from "@/components/Statements";
import { Story } from "@/components/Story";
import { Resurface } from "@/components/Resurface";
import { Private } from "@/components/Private";
import { Install } from "@/components/Install";
import { Footer } from "@/components/Footer";

export default function Home() {
  return (
    <Desktop>
      <MenuBar />
      <main>
        <Hero />
        <Statements />
        <Story />
        <Resurface />
        <Private />
        <Install />
      </main>
      <Footer />
    </Desktop>
  );
}
