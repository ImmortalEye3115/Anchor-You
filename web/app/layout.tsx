import type { Metadata, Viewport } from "next";
import {
  DM_Sans,
  JetBrains_Mono,
  Literata,
  Playfair_Display,
} from "next/font/google";
import { lookScript, usualLookCss } from "@/features/look/apply";
import { themeColorScript } from "@/lib/theme";
import { Providers } from "./providers";
import "./globals.css";

const dmSans = DM_Sans({
  variable: "--font-dm-sans",
  subsets: ["latin"],
  display: "swap",
});

const playfair = Playfair_Display({
  variable: "--font-playfair",
  subsets: ["latin"],
  display: "swap",
});

const jetBrainsMono = JetBrains_Mono({
  variable: "--font-jetbrains-mono",
  subsets: ["latin"],
  display: "swap",
});

// Only fetched by those who choose it.
const literata = Literata({
  variable: "--font-literata",
  subsets: ["latin"],
  style: ["normal", "italic"],
  display: "swap",
  preload: false,
});

export const metadata: Metadata = {
  title: "Anchor Notes",
  description: "Your thoughts, secured",
  other: {
    "apple-mobile-web-app-title": "Anchor Notes",
  },
};

export const viewport: Viewport = {
  interactiveWidget: "resizes-content",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html
      lang="en"
      suppressHydrationWarning
      className={`${dmSans.variable} ${playfair.variable} ${jetBrainsMono.variable} ${literata.variable}`}
    >
      <body>
        <style
          id="look"
          suppressHydrationWarning
          // biome-ignore lint/security/noDangerouslySetInnerHtml: our own colors
          dangerouslySetInnerHTML={{ __html: usualLookCss }}
        />
        <script
          // biome-ignore lint/security/noDangerouslySetInnerHtml: a fixed script
          dangerouslySetInnerHTML={{ __html: lookScript }}
        />
        <script
          // biome-ignore lint/security/noDangerouslySetInnerHtml: a fixed script
          dangerouslySetInnerHTML={{ __html: themeColorScript }}
        />
        <Providers>{children}</Providers>
      </body>
    </html>
  );
}
