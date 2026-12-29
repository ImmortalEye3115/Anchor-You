"use client";

import * as React from "react";
import { Field } from "@/components/ui/field";
import { PasswordInput } from "@/components/ui/input";
import { onlyDigits, waitOf } from "./pin";

export const PinField = React.forwardRef<
  HTMLInputElement,
  {
    label?: string;
    value: string;
    onChange: (pin: string) => void;
    error?: string | null;
    help?: string;
    aside?: React.ReactNode;
    autoFocus?: boolean;
    disabled?: boolean;
  }
>(({ label = "PIN", value, onChange, error, help, aside, ...props }, ref) => (
  <Field label={label} help={help} error={error} aside={aside}>
    <PasswordInput
      ref={ref}
      value={value}
      inputMode="numeric"
      autoComplete="off"
      onChange={(e) => onChange(onlyDigits(e.target.value))}
      {...props}
    />
  </Field>
));
PinField.displayName = "PinField";

export function ForgotPin({ onClick }: { onClick: () => void }) {
  return (
    <button
      type="button"
      className="cursor-pointer border-0 bg-transparent p-0 font-medium text-accent-ink text-small underline-offset-2 hover:underline"
      onClick={onClick}
    >
      Forgot PIN?
    </button>
  );
}

/** Counts down after too many wrong ones; `start` takes the failed request. */
export function usePinWait() {
  const [until, setUntil] = React.useState(0);
  const [seconds, setSeconds] = React.useState(0);
  React.useEffect(() => {
    if (!until) return;
    const tick = () => {
      const left = Math.max(0, Math.ceil((until - Date.now()) / 1000));
      setSeconds(left);
      if (!left) setUntil(0);
    };
    tick();
    const timer = setInterval(tick, 250);
    return () => clearInterval(timer);
  }, [until]);
  const start = React.useCallback((error: unknown): boolean => {
    const wait = waitOf(error);
    if (wait === null) return false;
    setUntil(Date.now() + wait * 1000);
    return true;
  }, []);
  return {
    isWaiting: seconds > 0,
    message:
      seconds > 0
        ? `Too many attempts. Try again in ${seconds} second${seconds === 1 ? "" : "s"}.`
        : null,
    start,
  };
}
