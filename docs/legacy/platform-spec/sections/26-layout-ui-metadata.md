# 26 — Layout and UI Metadata

Status: **IMPLEMENTED EXPERIMENTAL SCALAR DEFAULT LAYOUTS**

## Implemented boundary

FluidWeb stores presentation layout definitions in the resolved entity metadata
graph. Administration can configure the default scalar `list`, `detail` and
`edit` layouts for an administrator-defined entity. Writes pass through
`LayoutManager`, including validation, lifecycle events and optimistic metadata
version checks.

The Generic Record metadata projection resolves each configured layout against
the scalar fields executable by the current Record Engine and the caller's
Access context. A stored field that is unsupported or inaccessible is omitted;
the browser never receives it merely because an administrator placed it in a
layout.

## Initial workspace behavior

- `list` determines the ordered record-table columns;
- `detail` determines the ordered read-only record view;
- `edit` determines both create and edit field order;
- a seeded version-one layout with no placements falls back to all accessible
  scalar fields, preserving compatibility for existing entities;
- a later explicitly saved empty layout stays empty rather than silently
  inventing placements;
- server-side Access and record validation remain authoritative regardless of
  what the layout displays.

The Administration editor extends the existing Entity Manager. It does not
create a separate builder application or a parallel presentation model.

## Explicitly deferred

- search and related layouts;
- multiple named layouts and role/team Layout Sets;
- multiple editable sections, tabs, panels and drag-and-drop canvas behavior;
- runtime Dynamic Logic presentation evaluation;
- relationship, composite, file and extension-contributed field components;
- final layout compatibility/versioning guarantees.
