---
name: NetMerge Studio
description: A native macOS operations surface that makes live network flow legible.
colors:
  inbound-cyan: "#2ED1C7"
  outbound-coral: "#FF6147"
  healthy-green: "#61D173"
  warning-amber: "#FFB83D"
  graphite-dark: "#1F1F1F"
  separator-dark: "#4A4A4A"
typography:
  display:
    fontFamily: "-apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "28px"
    fontWeight: 600
    lineHeight: 1.15
  title:
    fontFamily: "-apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "20px"
    fontWeight: 600
    lineHeight: 1.2
  body:
    fontFamily: "-apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "13px"
    fontWeight: 400
    lineHeight: 1.4
  measurement:
    fontFamily: "-apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "20px"
    fontWeight: 600
    lineHeight: 1.2
rounded:
  surface: "14px"
  control: "6px"
spacing:
  xs: "5px"
  sm: "8px"
  md: "12px"
  lg: "18px"
  section: "22px"
  page: "26px"
components:
  surface:
    backgroundColor: "{colors.graphite-dark}"
    rounded: "{rounded.surface}"
    padding: "{spacing.lg}"
  button-primary:
    backgroundColor: "{colors.inbound-cyan}"
    textColor: "{colors.graphite-dark}"
    rounded: "{rounded.control}"
    padding: "6px 12px"
  measurement-inbound:
    textColor: "{colors.inbound-cyan}"
    typography: "{typography.measurement}"
  measurement-outbound:
    textColor: "{colors.outbound-coral}"
    typography: "{typography.measurement}"
---

# Design System: NetMerge Studio

## Overview

**Creative North Star: "The Connected Systems Manual"**

NetMerge Studio combines the discipline of an Olivetti-era technical manual with a familiar native macOS operating surface. The interface is dense enough to compare live links, but never disguises standard controls or invents a separate control language. System materials provide the shell; aligned rules, measurements, and the live flow diagram provide the product's own voice.

The hierarchy is operational: state first, rates second, controls only where they apply. Cyan and coral travel consistently from aggregate measurement to individual interfaces, turning color into an explanatory system rather than decoration.

**Key Characteristics:**

- Native macOS shell and controls.
- Compact, aligned measurement fields.
- Warm graphite tonal layering in Dark Mode, with system-provided Light Mode adaptation.
- Cyan inbound and coral outbound traces shared by charts, diagrams, and numbers.
- Green and amber reserved for operational meaning.

## Colors

The palette is restrained, functional, and bi-directional: traffic direction owns the two accents while system colors own the surrounding chrome.

### Primary

- **Inbound Cyan:** download values, inbound chart line, aggregate-to-link traces, and active network emphasis.
- **Outbound Coral:** upload values, outbound chart line, trace pairing, and destructive stop emphasis when context requires it.

### Secondary

- **Healthy Green:** connected, active, verified, or successfully applied state.
- **Warning Amber:** degraded connectivity or an operational warning that still permits recovery.

### Neutral

- **Graphite Dark:** observed Dark Mode panel ground; actual window and control neutrals remain semantic macOS colors so Light Mode stays native.
- **Separator Dark:** quiet rules between measurements and operational groups.

**The Direction Has a Color Rule.** Cyan always means inbound/download and coral always means outbound/upload; never swap them between screens.

**The State Earns Saturation Rule.** Green and amber appear only when they communicate current state.

## Typography

**Display Font:** SF Pro Rounded via the macOS system rounded design
**Body Font:** SF Pro via the macOS system font
**Label/Mono Font:** SF Mono via the macOS system monospaced design

**Character:** Rounded headings make the utility approachable; tabular and monospaced measurements preserve the exactness of an instrument without turning the whole product into a terminal.

### Hierarchy

- **Display** (semibold, 28px): page and operating-state headings.
- **Title** (semibold, native title size): selected link and major panel identity.
- **Body** (regular, native body size): instructions, labels, and recovery text.
- **Measurement** (semibold, native title-3 size, tabular digits): rates, weights, limits, PIDs, and flow counts.
- **Label** (semibold caption-2, 0.8pt tracking, uppercase): short measurement categories such as DOWNLOAD and UPLOAD.

**The Data Keeps Its Columns Rule.** Changing rates never move neighboring labels; use tabular digits and fixed alignment.

## Layout

The app uses a native `NavigationSplitView` with a stable sidebar and an operational detail canvas. Pages use 26pt outer padding and 22pt vertical section rhythm. Related controls sit in 18pt groups; labels and values close at 5–8pt.

Dashboard information flows from aggregate state to history, then through the distribution diagram to per-interface rows. Connection editing uses a compact master list and detail inspector so comparison stays visible while a single link is edited. Wide windows should add useful columns or detail, never merely stretch prose.

## Elevation & Depth

Depth is tonal and structural. Panels use semantic control backgrounds, one subtle separator stroke, and no decorative shadow. Selected rows use the native macOS selection material.

**The Flat-By-Default Rule.** Separation comes from tone, spacing, and rules; shadow is not part of the current system.

## Shapes

Operational panels use gently curved continuous corners (14pt). Native buttons, sliders, pickers, lists, and toggles retain their system shapes. Pills are not a container vocabulary.

## Components

### Buttons

- **Shape:** native macOS bordered or bordered-prominent control.
- **Primary:** inbound cyan for constructive actions; outbound coral for stopping an active engine.
- **States:** native hover and focus; disabled until an operation is valid or changes are dirty.

### Cards / Containers

- **Corner Style:** continuous 14pt radius.
- **Background:** semantic control background with a quiet separator stroke.
- **Shadow Strategy:** none.
- **Internal Padding:** 18pt.

### Inputs / Fields

- **Style:** native sliders, toggles, segmented pickers, and pop-up buttons.
- **Focus:** native keyboard focus ring.
- **Disabled:** visibly disabled when no change can be applied.

### Navigation

Use the macOS sidebar with SF Symbols and native selection. Keep permanent product areas in the sidebar; keep immediate engine actions in the window toolbar and menu bar.

### Live Flow Trace

Two parallel curves—cyan inbound and coral outbound—leave the aggregate node and connect to each active interface. This is the reusable signature for explaining one total composed from multiple physical links.

## Do's and Don'ts

### Do:

- **Do** show real values or an explicit unavailable/loading state.
- **Do** connect aggregate data to its contributing interfaces with the directional color system.
- **Do** keep comparison lists compact and move editing into a focused inspector.
- **Do** expose state and rate together to VoiceOver.

### Don't:

- **Don't** use cyan or coral as generic decoration.
- **Don't** replace native controls with themed replicas.
- **Don't** hide restart requirements or present unapplied values as active.
- **Don't** simulate operational traffic, engine state, or connectivity.
