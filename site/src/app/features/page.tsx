import { DocPage, docMetadata } from "@/components/DocPage";
import { Features } from "@/components/Features";

export const metadata = docMetadata("features");

export default function Page() {
  return (
    <DocPage slug="features" wide>
      <Features />
    </DocPage>
  );
}
