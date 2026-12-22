/**
 * Paging controls.
 *
 * States the range and the total before the buttons: "which page am I on"
 * is less useful than "how much is there", especially on an audit log where
 * the total is itself the answer to a question.
 */
export function Pager({ page, pages, total, perPage, label, onPage }: {
  page: number;
  pages: number;
  total: number;
  perPage: number;
  label: string;
  onPage: (page: number) => void;
}) {
  if (total === 0) return null;

  const first = (page - 1) * perPage + 1;
  const last = Math.min(page * perPage, total);

  return (
    <div className="mt-4 flex flex-wrap items-center justify-between gap-3">
      <p className="text-xs text-slate-500 dark:text-slate-400">
        Showing <span className="tabular-nums">{first.toLocaleString()}</span>–
        <span className="tabular-nums">{last.toLocaleString()}</span> of{" "}
        <span className="tabular-nums">{total.toLocaleString()}</span> {label}
      </p>

      {pages > 1 && (
        <div className="flex items-center gap-2">
          <button
            className="btn-ghost text-xs"
            disabled={page <= 1}
            onClick={() => onPage(page - 1)}
          >
            Previous
          </button>
          <span className="text-xs tabular-nums text-slate-500 dark:text-slate-400">
            {page} of {pages}
          </span>
          <button
            className="btn-ghost text-xs"
            disabled={page >= pages}
            onClick={() => onPage(page + 1)}
          >
            Next
          </button>
        </div>
      )}
    </div>
  );
}
