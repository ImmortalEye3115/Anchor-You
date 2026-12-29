"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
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
import { LoadFailedRow } from "@/components/ui/empty-state";
import { Field, FormAlert } from "@/components/ui/field";
import { PasswordInput } from "@/components/ui/input";
import { Switch } from "@/components/ui/switch";
import { toast } from "@/components/ui/toast";
import { useAuthStore } from "@/features/auth/store";
import {
  FEWEST_DIGITS,
  type PinStatus,
  pinQuery,
  removePin,
  setPin,
  statusOf,
  updatePin,
} from "@/features/locked-notes/pin";
import {
  ForgotPin,
  PinField,
  usePinWait,
} from "@/features/locked-notes/pin-field";
import { useLastShown } from "@/lib/hooks/use-last-shown";
import { Row, RowText, SaveStatus, useSaveStatus } from "./settings-blocks";

const NOT_SAVED = "Failed to save PIN. Check your connection.";
const TOO_SHORT = `At least ${FEWEST_DIGITS} digits.`;

type Task = "set" | "change" | "remove";

const TASKS: Record<Task, { label: string; title: string; done: string }> = {
  set: { label: "Set PIN", title: "Set PIN", done: "PIN set" },
  change: { label: "Change PIN", title: "Change PIN", done: "PIN changed" },
  remove: { label: "Remove PIN", title: "Remove PIN?", done: "PIN removed" },
};

/** The PIN for locked notes, and whether it is asked for. */
export function NotesPinRows() {
  const queryClient = useQueryClient();
  const withPassword = useAuthStore((s) => s.user?.hasPassword !== false);
  const pin = useQuery(pinQuery);
  const [task, setTask] = React.useState<Task | null>(null);
  const [switchStatus, setSwitchStatus] = useSaveStatus();

  const fallback = useMutation({
    mutationFn: (isFallback: boolean) => updatePin({ isFallback }),
    onMutate: (isFallback) => {
      setSwitchStatus("saving");
      const before = pin.data;
      if (before)
        queryClient.setQueryData(pinQuery.queryKey, { ...before, isFallback });
      return before;
    },
    onSuccess: (status) => {
      queryClient.setQueryData(pinQuery.queryKey, status);
      setSwitchStatus("saved");
    },
    onError: (_, __, before) => {
      queryClient.setQueryData(pinQuery.queryKey, before);
      setSwitchStatus("failed");
    },
  });

  if (pin.isError && !pin.data)
    return (
      <Row>
        <LoadFailedRow
          className="flex-1"
          message="Failed to load settings."
          onRetry={() => pin.refetch()}
          isRetrying={pin.isFetching}
        />
      </Row>
    );

  const isSet = !!pin.data?.isSet;
  return (
    <>
      <Row>
        <RowText
          title="PIN"
          text={
            withPassword
              ? "Unlock notes with a PIN instead of your password."
              : "Unlock your locked notes with a PIN."
          }
        />
        <div className="flex flex-wrap gap-2">
          <Button
            variant="secondary"
            disabled={!pin.data}
            onClick={() => setTask(isSet ? "change" : "set")}
          >
            {isSet ? "Change PIN" : "Set PIN"}
          </Button>
          {/* Nothing else opens the notes of an account without a password. */}
          {isSet && withPassword && (
            <Button variant="danger" onClick={() => setTask("remove")}>
              Remove PIN
            </Button>
          )}
        </div>
      </Row>
      {withPassword && (
        <Row>
          <RowText
            title={
              <label htmlFor="lock-pin-fallback">Use PIN as fallback</label>
            }
            text="When off, your account password is used instead."
            saved={<SaveStatus state={switchStatus} />}
          />
          <Switch
            id="lock-pin-fallback"
            disabled={!isSet}
            checked={isSet && !!pin.data?.isFallback}
            onCheckedChange={(isOn) => fallback.mutate(isOn)}
          />
        </Row>
      )}
      <PinDialog
        task={task}
        proof={pin.data?.proof ?? null}
        onClose={() => setTask(null)}
      />
    </>
  );
}

function PinDialog({
  task,
  proof,
  onClose,
}: {
  task: Task | null;
  proof: PinStatus["proof"];
  onClose: () => void;
}) {
  const queryClient = useQueryClient();
  const isOpen = task !== null;
  const shown = useLastShown(task ?? "set", isOpen);
  const [secret, setSecret] = React.useState("");
  const [pin, setNewPin] = React.useState("");
  const [again, setAgain] = React.useState("");
  const [errors, setErrors] = React.useState<{
    secret?: string;
    pin?: string;
    again?: string;
    form?: string;
  }>({});
  const [hasForgotten, setHasForgotten] = React.useState(false);
  const secretInput = React.useRef<HTMLInputElement>(null);
  const pinWait = usePinWait();
  const mustSignInAgain = proof === "signIn" || hasForgotten;

  const save = useMutation({
    mutationFn: () => {
      const given =
        proof === "password"
          ? { password: secret }
          : proof === "pin"
            ? { currentPin: secret }
            : null;
      return shown === "remove" ? removePin(given) : setPin(pin, given);
    },
    onSuccess: (status) => {
      queryClient.setQueryData(pinQuery.queryKey, status);
      toast.success(TASKS[shown].done);
      onClose();
    },
    onError: (e: Error) => {
      if (pinWait.start(e)) return setSecret("");
      const status = statusOf(e);
      if (status === 409) void queryClient.invalidateQueries(pinQuery);
      if (status !== 403) return setErrors({ form: NOT_SAVED });
      setSecret("");
      setErrors({
        secret: proof === "pin" ? "PIN incorrect" : "Password incorrect",
      });
      secretInput.current?.focus();
    },
  });

  React.useEffect(() => {
    if (isOpen) return;
    setSecret("");
    setNewPin("");
    setAgain("");
    setErrors({});
    setHasForgotten(false);
  }, [isOpen]);

  const submit = (e: React.FormEvent) => {
    e.preventDefault();
    if (save.isPending) return;
    if (shown !== "remove") {
      if (pin.length < FEWEST_DIGITS) return setErrors({ pin: TOO_SHORT });
      if (pin !== again) return setErrors({ again: "PINs don’t match" });
    }
    setErrors({});
    save.mutate();
  };

  const needsSecret = proof === "password" || proof === "pin";
  const isReady =
    (!needsSecret || (!!secret && !(proof === "pin" && pinWait.isWaiting))) &&
    (shown === "remove" || (!!pin && !!again));
  const isPrimary = shown !== "remove";
  const description =
    shown === "remove"
      ? "Locked notes will use your account password instead."
      : shown === "change" && proof === "password"
        ? "Enter your password to change your PIN."
        : null;

  return (
    <Dialog
      open={isOpen}
      onOpenChange={(next) => !next && !save.isPending && onClose()}
    >
      <DialogContent
        showClose={false}
        {...(!description && { "aria-describedby": undefined })}
      >
        <form className="contents" onSubmit={submit}>
          <DialogHeader>
            <DialogTitle className="pr-0">{TASKS[shown].title}</DialogTitle>
            {description && (
              <DialogDescription>{description}</DialogDescription>
            )}
          </DialogHeader>
          <DialogBody className="grid gap-4">
            {mustSignInAgain ? (
              <FormAlert tone="info">
                Sign in again to reset your PIN.
              </FormAlert>
            ) : (
              <>
                {proof === "password" && (
                  <Field label="Password" error={errors.secret}>
                    <PasswordInput
                      ref={secretInput}
                      value={secret}
                      autoComplete="current-password"
                      autoFocus
                      onChange={(e) => {
                        setSecret(e.target.value);
                        setErrors({});
                      }}
                    />
                  </Field>
                )}
                {proof === "pin" && (
                  <PinField
                    ref={secretInput}
                    value={secret}
                    autoFocus
                    onChange={(value) => {
                      setSecret(value);
                      setErrors({});
                    }}
                    error={pinWait.message ?? errors.secret}
                    aside={<ForgotPin onClick={() => setHasForgotten(true)} />}
                  />
                )}
                {shown !== "remove" && (
                  <>
                    <PinField
                      label="New PIN"
                      value={pin}
                      autoFocus={!needsSecret}
                      onChange={(value) => {
                        setNewPin(value);
                        setErrors({});
                      }}
                      help={TOO_SHORT}
                      error={errors.pin}
                    />
                    <PinField
                      label="Confirm PIN"
                      value={again}
                      onChange={(value) => {
                        setAgain(value);
                        setErrors({});
                      }}
                      error={errors.again}
                    />
                  </>
                )}
                {errors.form && <FormAlert>{errors.form}</FormAlert>}
              </>
            )}
          </DialogBody>
          <DialogFooter>
            <Button
              type="button"
              variant="quiet"
              disabled={save.isPending}
              onClick={onClose}
            >
              Cancel
            </Button>
            {!mustSignInAgain && (
              <Button
                type="submit"
                variant={isPrimary ? undefined : "destructive"}
                disabled={!isReady}
                busy={save.isPending && "Saving…"}
              >
                {TASKS[shown].label}
              </Button>
            )}
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
