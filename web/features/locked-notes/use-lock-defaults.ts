"use client";

import {
  type QueryClient,
  queryOptions,
  useQuery,
} from "@tanstack/react-query";
import { getLockDefaults, type LockOptions } from "./api";

export const lockDefaultsQuery = queryOptions({
  queryKey: ["lock-defaults"],
  queryFn: getLockDefaults,
});

const MOST_PRIVATE: LockOptions = { showTitle: false, isSearchable: false };

export function useLockDefaults(): LockOptions {
  return useQuery(lockDefaultsQuery).data ?? MOST_PRIVATE;
}

export function fetchLockDefaults(
  queryClient: QueryClient,
): Promise<LockOptions> {
  return queryClient.ensureQueryData(lockDefaultsQuery);
}
