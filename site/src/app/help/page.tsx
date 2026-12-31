import { DocPage, docMetadata } from "@/components/DocPage";

export const metadata = docMetadata("help");

export default function Page() {
  return <DocPage slug="help" />;
}
