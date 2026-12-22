export function Badge({ value, label }: { value: string; label?: string }) {
  return <span className={`badge ${value}`}>{label ?? value.replace(/_/g, " ")}</span>;
}

export function YesNo({ value, yes = "yes", no = "no" }:
  { value: boolean; yes?: string; no?: string }) {
  return <span className={`badge ${value ? "yes" : "no"}`}>{value ? yes : no}</span>;
}
