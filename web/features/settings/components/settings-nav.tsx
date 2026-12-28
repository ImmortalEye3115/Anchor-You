"use client";

import {
  HardDriveDownload,
  Info,
  KeyRound,
  Lock,
  LockKeyhole,
  SunMoon,
  Trash2,
  UserRound,
} from "lucide-react";
import * as React from "react";
import { glidePill, prefersReducedMotion } from "@/lib/motion";
import { onUserScroll } from "@/lib/user-scroll";
import { cn } from "@/lib/utils";

const SECTIONS = [
  { id: "profile", label: "Profile", icon: UserRound },
  { id: "appearance", label: "Appearance", icon: SunMoon },
  { id: "locked-notes", label: "Locked notes", icon: LockKeyhole },
  { id: "token", label: "API token", icon: KeyRound },
  { id: "data", label: "Import and export", icon: HardDriveDownload },
  { id: "password", label: "Password", icon: Lock },
  { id: "delete-account", label: "Delete account", icon: Trash2 },
  { id: "about", label: "About", icon: Info },
] as const;

/** Down the side of the page, or as a row of pills for its header. */
export function SettingsNav({ isRow = false }: { isRow?: boolean }) {
  const navRef = React.useRef<HTMLElement>(null);
  const [activeSection, setActiveSection] = React.useState<string>(
    SECTIONS[0].id,
  );
  const activeSectionRef = React.useRef<string>(SECTIONS[0].id);
  const isClickedSectionHeldRef = React.useRef(false);

  const highlight = React.useCallback(
    (id: string) => {
      const prev = activeSectionRef.current;
      if (prev === id) return;
      activeSectionRef.current = id;
      const nav = navRef.current;
      const from = nav?.querySelector<HTMLElement>(`[data-go="${prev}"]`);
      const to = nav?.querySelector<HTMLElement>(`[data-go="${id}"]`);
      if (nav && to && isRow)
        nav.scrollTo({
          left: to.offsetLeft - (nav.clientWidth - to.offsetWidth) / 2,
          behavior: prefersReducedMotion() ? "auto" : "smooth",
        });
      else if (nav && from && to && nav.offsetParent)
        glidePill(nav, from, to, "rounded-md bg-foreground/6");
      setActiveSection(id);
    },
    [isRow],
  );

  React.useEffect(() => {
    const scroller = document.querySelector<HTMLElement>(
      `[data-slot="page-scroll"]`,
    );
    if (!scroller) return;
    const onScroll = () => {
      if (isClickedSectionHeldRef.current) return;
      const scrollerTop = scroller.getBoundingClientRect().top;
      let inView: string = SECTIONS[0].id;
      for (const section of SECTIONS) {
        const sectionEl = document.getElementById(`set-${section.id}`);
        if (
          sectionEl &&
          sectionEl.getBoundingClientRect().top - scrollerTop < 120
        )
          inView = section.id;
      }
      if (
        scroller.scrollTop + scroller.clientHeight >=
        scroller.scrollHeight - 4
      )
        inView = SECTIONS[SECTIONS.length - 1].id;
      highlight(inView);
    };
    scroller.addEventListener("scroll", onScroll, { passive: true });
    const stopWatching = onUserScroll(
      scroller,
      () => {
        isClickedSectionHeldRef.current = false;
      },
      "[data-settings-nav]",
    );
    return () => {
      scroller.removeEventListener("scroll", onScroll);
      stopWatching();
    };
  }, [highlight]);

  return (
    <nav
      ref={navRef}
      data-settings-nav
      aria-label="Settings sections"
      className={
        isRow
          ? "relative flex gap-1.5 overflow-x-auto px-gutter-phone scrollbar-none"
          : "sticky top-20 isolate grid gap-px max-md:hidden"
      }
    >
      {SECTIONS.map((section) => (
        <a
          key={section.id}
          href={`#set-${section.id}`}
          data-go={section.id}
          aria-current={activeSection === section.id ? "location" : undefined}
          onClick={(e) => {
            e.preventDefault();
            isClickedSectionHeldRef.current = true;
            highlight(section.id);
            document.getElementById(`set-${section.id}`)?.scrollIntoView({
              behavior: prefersReducedMotion() ? "auto" : "smooth",
              block: "start",
            });
          }}
          className={cn(
            "relative flex h-8.5 items-center gap-2.5 rounded-md px-2.5 font-medium text-muted-foreground text-ui no-underline hover:bg-foreground/6 hover:text-foreground aria-[current=location]:bg-foreground/6 aria-[current=location]:font-semibold aria-[current=location]:text-foreground [&>svg]:size-4 aria-[current=location]:[&>svg]:text-accent-strong",
            isRow &&
              "h-8 flex-none rounded-pill bg-muted px-3 aria-[current=location]:bg-foreground/16 [&>svg]:hidden",
          )}
        >
          <section.icon aria-hidden />
          {section.label}
        </a>
      ))}
    </nav>
  );
}
