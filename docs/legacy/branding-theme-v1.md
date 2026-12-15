# Branding theme v1

FluidWeb exposes one administrator-owned primary color and one accent color as
`--fw-primary` and `--fw-accent` in the shared platform shell. `platform.css`
is the only bridge from those source values to component styling. Pages must
use shared component classes rather than copying saved color values or adding
page-specific branding rules.

The primary color represents identity, actions, links, focus and active
selection. Derived hover, active, soft-background, border and focus-ring tokens
are computed centrally with CSS `color-mix()`. Filled and outline primary
buttons cover normal, hover, active, disabled and keyboard-focus states. Common
Bootstrap primary utilities plus navigation, pagination, list, dropdown,
progress and alert states consume the same tokens, including components not yet
rendered by a current page.

Accent is separate secondary emphasis. It is not silently substituted for
Bootstrap secondary/status semantics; required markers and core emphasis badges
consume the shared accent tokens explicitly.

This is a compatibility correction for the existing Bootstrap-based interface,
not the planned Gate 2 component registry or a complete design system. The
current contract retains Bootstrap's white foreground on primary action
surfaces. Automatic foreground selection for arbitrary very light custom colors
requires a later explicit accessibility/contrast contract.
