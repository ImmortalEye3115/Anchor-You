"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useRouter } from "next/navigation";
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
import { Skeleton } from "@/components/ui/skeleton";
import { verifyPassword } from "@/features/auth/api";
import { useAuthStore } from "@/features/auth/store";
import { FEWEST_DIGITS, pinQuery, statusOf, verifyPin, wayIn } from "./pin";
import { ForgotPin, PinField, usePinWait } from "./pin-field";
import { NEEDS_PIN, PIN_SETTINGS } from "./pin-offer";
import { useLocksStore } from "./store";

const FAILED = "Error, try again later";

/** Asks for the PIN or the account's password before something locked opens. */
export function PasswordDialog() {
  const router = useRouter();
  const queryClient = useQueryClient();
  const question = useLocksStore((s) => s.question);
  const settle = useLocksStore((s) => s.settle);
  const withPassword = useAuthStore((s) => s.user?.hasPassword !== false);
  const [typed, setTyped] = React.useState("");
  const [error, setError] = React.useState<string | null>(null);
  const [hasForgotten, setHasForgotten] = React.useState(false);
  const input = React.useRef<HTMLInputElement>(null);
  const pinWait = usePinWait();
  // Kept while the dialog closes.
  const [shown, setShown] = React.useState(question);
  if (question && question !== shown) setShown(question);
  const isOpen = !!question;

  const pin = useQuery({ ...pinQuery, enabled: isOpen, staleTime: 0 });
  // Without an answer the password still works, if there is one.
  const way = pin.data
    ? wayIn(pin.data, withPassword, !!shown?.isForNotes)
    : withPassword && (pin.isError || !shown?.isForNotes)
      ? "password"
      : null;
  const asked = hasForgotten && withPassword ? "password" : way;
  const mustSignInAgain = hasForgotten && !withPassword;
  const canType = (asked === "pin" || asked === "password") && !mustSignInAgain;

  const description =
    shown?.description ??
    (asked === "password" ? shown?.passwordDescription : undefined);

  const verify = useMutation({
    mutationFn: (value: string) =>
      asked === "pin"
        ? verifyPin(value, question?.noteId)
        : verifyPassword(value, question?.noteId),
    onSuccess: settle,
    onError: (e: Error) => {
      const status = statusOf(e);
      setTyped("");
      // Another device changed what to ask for.
      if (asked === "pin" && status === 409)
        void queryClient.invalidateQueries(pinQuery);
      else if (!pinWait.start(e))
        setError(
          status === 403
            ? asked === "pin"
              ? "PIN incorrect"
              : "Password incorrect"
            : FAILED,
        );
      input.current?.focus();
    },
  });

  React.useEffect(() => {
    if (isOpen) return;
    setTyped("");
    setError(null);
    setHasForgotten(false);
  }, [isOpen]);

  const type = (value: string) => {
    setTyped(value);
    setError(null);
  };
  const isBlocked = asked === "pin" && pinWait.isWaiting;
  const isReady =
    !isBlocked && typed.length >= (asked === "pin" ? FEWEST_DIGITS : 1);

  return (
    <Dialog open={isOpen} onOpenChange={(next) => !next && settle(null)}>
      <DialogContent
        showClose={false}
        {...(!description && { "aria-describedby": undefined })}
      >
        <form
          className="contents"
          onSubmit={(e) => {
            e.preventDefault();
            if (canType && isReady && !verify.isPending) verify.mutate(typed);
          }}
        >
          <DialogHeader>
            <DialogTitle className="pr-0">{shown?.title}</DialogTitle>
            {description && (
              <DialogDescription>{description}</DialogDescription>
            )}
          </DialogHeader>
          <DialogBody>
            {mustSignInAgain ? (
              <FormAlert tone="info">
                Sign in again to reset your PIN.
              </FormAlert>
            ) : asked === "pin" ? (
              <PinField
                key="pin"
                ref={input}
                value={typed}
                autoFocus
                onChange={type}
                error={pinWait.message ?? error}
                aside={
                  <ForgotPin
                    onClick={() => {
                      type("");
                      setHasForgotten(true);
                    }}
                  />
                }
              />
            ) : asked === "password" ? (
              <Field key="password" label="Password" error={error}>
                <PasswordInput
                  ref={input}
                  value={typed}
                  autoComplete="current-password"
                  autoFocus
                  onChange={(e) => type(e.target.value)}
                />
              </Field>
            ) : asked === "none" ? (
              <FormAlert tone="info">{NEEDS_PIN}</FormAlert>
            ) : pin.isError ? (
              <FormAlert>{FAILED}</FormAlert>
            ) : (
              <Skeleton className="h-field w-full rounded-field" />
            )}
          </DialogBody>
          <DialogFooter>
            <Button type="button" variant="quiet" onClick={() => settle(null)}>
              Cancel
            </Button>
            {canType && (
              <Button
                type="submit"
                disabled={!isReady}
                busy={verify.isPending && "Checking…"}
              >
                {shown?.confirmLabel}
              </Button>
            )}
            {asked === "none" && (
              <Button
                type="button"
                onClick={() => {
                  settle(null);
                  router.push(PIN_SETTINGS);
                }}
              >
                Settings
              </Button>
            )}
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
