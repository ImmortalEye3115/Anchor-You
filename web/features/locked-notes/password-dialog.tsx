"use client";

import { useMutation } from "@tanstack/react-query";
import { HTTPError } from "ky";
import * as React from "react";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogBody,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Field, FormAlert } from "@/components/ui/field";
import { PasswordInput } from "@/components/ui/input";
import { verifyPassword } from "@/features/auth/api";
import { useAuthStore } from "@/features/auth/store";
import { useLocksStore } from "./store";

/** Asks for the account's password before something locked opens. */
export function PasswordDialog() {
  const question = useLocksStore((s) => s.question);
  const settle = useLocksStore((s) => s.settle);
  const hasPassword = useAuthStore((s) => s.user?.hasPassword !== false);
  const [password, setPassword] = React.useState("");
  const [passwordError, setPasswordError] = React.useState<string | null>(null);
  const passwordInput = React.useRef<HTMLInputElement>(null);
  // Kept while the dialog closes.
  const [shown, setShown] = React.useState(question);
  if (question && question !== shown) setShown(question);
  const isOpen = !!question;

  const verify = useMutation({
    mutationFn: (typed: string) => verifyPassword(typed, question?.noteId),
    onSuccess: settle,
    onError: (e: Error) => {
      const isWrong = e instanceof HTTPError && e.response.status === 403;
      if (isWrong) setPassword("");
      setPasswordError(
        isWrong
          ? "That isn’t your password."
          : "Couldn’t check your password. Try again in a moment.",
      );
      passwordInput.current?.focus();
    },
  });

  React.useEffect(() => {
    if (isOpen) return;
    setPassword("");
    setPasswordError(null);
  }, [isOpen]);

  return (
    <Dialog open={isOpen} onOpenChange={(next) => !next && settle(null)}>
      <DialogContent showClose={false}>
        <form
          className="contents"
          onSubmit={(e) => {
            e.preventDefault();
            if (password && !verify.isPending) verify.mutate(password);
          }}
        >
          <DialogHeader>
            <DialogTitle className="pr-0">{shown?.title}</DialogTitle>
            <DialogDescription>{shown?.description}</DialogDescription>
          </DialogHeader>
          <DialogBody>
            {hasPassword ? (
              <Field label="Password" error={passwordError}>
                <PasswordInput
                  ref={passwordInput}
                  value={password}
                  autoComplete="current-password"
                  autoFocus
                  onChange={(e) => {
                    setPassword(e.target.value);
                    setPasswordError(null);
                  }}
                />
              </Field>
            ) : (
              <FormAlert tone="info">
                You sign in through another service, so there is no password to
                ask for. Open locked notes in the mobile app.
              </FormAlert>
            )}
          </DialogBody>
          <DialogFooter>
            <Button type="button" variant="quiet" onClick={() => settle(null)}>
              Cancel
            </Button>
            {hasPassword && (
              <Button
                type="submit"
                disabled={!password}
                busy={verify.isPending && "Checking…"}
              >
                {shown?.confirmLabel}
              </Button>
            )}
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
