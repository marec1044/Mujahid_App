---
name: mujahid-ui-redesign
description: Redesign Mujahid Flutter UI to a premium, calm, spiritually uplifting, production-quality mobile experience. Use for visual redesign passes on Mujahid screens, especially Journey/JN, while preserving all business logic and behavior.
---

# Mujahid — Premium UI Redesign

Redesign the UI of the Mujahid Flutter application to achieve a genuinely high-end, production-quality mobile app experience.

## Design Direction

Think of the visual quality of premium lifestyle, wellness, and productivity applications.

The app should feel:
- Premium and sophisticated.
- Calm, minimal, and spiritually uplifting.
- Modern without looking trendy or generic.
- Consistent across every screen.
- Carefully crafted, with strong visual hierarchy and intentional details.

This is NOT a request for minor cosmetic adjustments.

## Visual Design Requirements

### 1. Layout & Composition
- Rework screen composition instead of simply adjusting padding.
- Establish a clear visual hierarchy.
- Use whitespace intentionally.
- Avoid unnecessary containers and nested cards.
- Make important information immediately noticeable.
- Ensure layouts feel balanced on both phones and tablets.

### 2. Typography
- Establish a consistent Arabic typography hierarchy.
- Use appropriate font weights and sizes.
- Make headings distinctive and readable.
- Pay attention to Arabic alignment, line height, and text spacing.

### 3. Colors
- Follow the existing Mujahid color palette and theme.
- Use the primary color with restraint.
- Use gold as a subtle accent, not a dominant color.
- Maintain excellent contrast and readability.
- Do not introduce random colors or gradients.

### 4. Components
- Redesign buttons, progress indicators, goal items, badges, icons, and navigation elements.
- Use consistent corner radii, borders, shadows, and spacing.
- Avoid excessive rounded cards.
- Use subtle interactions and animations only where appropriate.
- Make completed and pending states visually distinct.

### 5. Screen-Specific Direction — Journey Home

The Journey Home screen should feel like a premium personal progress dashboard.

- Make the active journey identity the visual anchor.
- Present daily progress in a distinctive and elegant way.
- Make daily goals easy to scan and interact with.
- Give completed goals a satisfying visual state.
- Give pending goals a clear but understated appearance.
- Avoid making every section look like an identical white card.
- Use visual rhythm and composition to guide the user's attention.

## Strict Engineering Constraints

**Do not modify application logic.**

Preserve:
- All business logic.
- State management and controllers.
- Providers and dependency injection.
- Navigation and routing.
- Callbacks and event handlers.
- Models and data structures.
- Conditions and validation.
- Existing functionality.

Only modify presentation-related code.

Do not:
- Change controller behavior.
- Replace existing state management.
- Add fake data.
- Remove existing functionality.
- Change navigation behavior.
- Install new packages unless absolutely necessary and explicitly approved.

Reuse the existing theme, colors, typography, and shared components wherever possible.

## Workflow

1. Inspect the existing theme and shared UI components before editing.
2. Understand the current screen structure and functionality.
3. Establish a consistent design language.
4. Redesign the requested screen substantially.
5. Check that all original interactions and functionality remain intact.
6. Run Flutter analysis and fix any UI-related errors introduced by your changes.

## Quality Standard

Do not consider the task complete just because padding, colors, shadows, or border radii have changed.

The final screen must look and feel noticeably different from the original, with a coherent premium design.

Prioritize design quality over the number of changes.

Before finishing, compare the original and redesigned screen and verify that the visual improvement is substantial.
