import { Header } from "./Header";
import { Hero } from "./Hero";
import { HowItWorks } from "./HowItWorks";
import { AudienceSection } from "./AudienceSection";
import { CategoriesSection } from "./CategoriesSection";
import { CTASection } from "./CTASection";
import { OtherProductsSection } from "./OtherProductsSection";
import { Footer } from "./Footer";

export function LandingPage() {
  return (
    <div className="min-h-screen overflow-x-hidden bg-background text-foreground">
      <Header />

      <main>
        <Hero />
        <HowItWorks />
        <AudienceSection />
        <CategoriesSection />
        <CTASection />
        <OtherProductsSection />
      </main>

      <Footer />
    </div>
  );
}
