import { useQuery } from "@tanstack/react-query";
import { Link } from "react-router-dom";
import { api } from "../api/client";

/**
 * Shown above every page when the licence needs attention.
 *
 * Sits in the layout rather than on the licence screen alone: somebody whose
 * change has just been refused needs to know why where they are, not after
 * going looking for a settings page.
 */
export function LicenceBanner() {
  const { data } = useQuery({
    queryKey: ["licence"],
    queryFn: api.licence,
    // The state changes on a timescale of days. Re-checking on every screen
    // would be a request per navigation to answer a question about months.
    staleTime: 5 * 60 * 1000,
    retry: false,
  });

  if (!data || data.state === "ok") return null;

  const restricted = data.state === "restricted";

  return (
    <div
      role="status"
      className={`border-b px-5 py-2.5 text-sm sm:px-8 ${
        restricted
          ? "border-rose-200 bg-rose-50 text-rose-900 dark:border-rose-900/50 dark:bg-rose-950/40 dark:text-rose-200"
          : "border-amber-200 bg-amber-50 text-amber-900 dark:border-amber-900/50 dark:bg-amber-950/40 dark:text-amber-200"
      }`}
    >
      <div className="mx-auto flex max-w-[1800px] flex-wrap items-center gap-x-2 gap-y-1">
        <strong>{restricted ? "Changes are paused." : "Licence:"}</strong>
        <span>{data.reason}</span>
        <Link to="/licence" className="font-medium underline underline-offset-2">
          Licence details
        </Link>
      </div>
    </div>
  );
}
