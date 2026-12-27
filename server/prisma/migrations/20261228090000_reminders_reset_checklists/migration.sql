-- A repeating reminder can untick its note's checklist each time it is due.
-- "timeZone" places the reminder's wall clock; "resetThrough" is the wall clock
-- up to which its times have been dealt with.
ALTER TABLE "NoteReminder" ADD COLUMN "resetsChecklist" BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE "NoteReminder" ADD COLUMN "timeZone" TEXT;
ALTER TABLE "NoteReminder" ADD COLUMN "resetThrough" TEXT;
