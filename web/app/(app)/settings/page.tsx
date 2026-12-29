"use client";

import { AnchorLogo } from "@/components/layout/anchor-logo";
import { AppPage, PageTitle } from "@/components/layout/app-page";
import {
  ApiTokenSection,
  AppearanceSection,
  DeleteAccountSection,
  ImportExportSection,
  LockedNotesSection,
  PasswordSection,
  ProfileSection,
  Row,
  Section,
  SettingsNav,
} from "@/features/settings";

export default function SettingsPage() {
  return (
    <AppPage
      title={<PageTitle>Settings</PageTitle>}
      tabs={<SettingsNav isRow />}
      scrollKey="settings"
    >
      <div className="grid grid-cols-[176px_minmax(0,640px)] items-start gap-10 pt-1 max-md:grid-cols-[minmax(0,1fr)]">
        <SettingsNav />
        <div className="grid min-w-0 gap-8">
          <ProfileSection />
          <AppearanceSection />
          <LockedNotesSection />
          <ApiTokenSection />
          <ImportExportSection />
          <PasswordSection />
          <DeleteAccountSection />
          <Section id="about" title="About">
            <Row>
              <div className="flex items-center gap-3">
                <AnchorLogo className="size-10 rounded-md shadow-edge" />
                <div className="grid">
                  <b className="font-semibold text-ui">
                    Anchor Notes {process.env.NEXT_PUBLIC_APP_VERSION}
                  </b>
                  <span className="text-meta text-muted-foreground">
                    Anchor You, a fork of Anchor by{" "}
                    <a
                      href="https://github.com/ZhFahim/anchor"
                      target="_blank"
                      rel="noreferrer"
                    >
                      ZhFahim
                    </a>
                    <br />
                    Fork by{" "}
                    <a
                      href="https://github.com/ImmortalEye3115/Anchor-You"
                      target="_blank"
                      rel="noreferrer"
                    >
                      ImmortalEye
                    </a>
                  </span>
                </div>
              </div>
            </Row>
          </Section>
        </div>
      </div>
    </AppPage>
  );
}
