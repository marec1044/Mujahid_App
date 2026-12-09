# Mujahid Design System

**Status**: Aligned with reference images (deep teal + gold Islamic-themed design)

---

## 1. Color Palette

| Token | Hex | Usage |
|-------|-----|-------|
| `primary` | `#0B4B4A` | Deep teal — primary brand, headers, active states |
| `gold` | `#F4C928` | Amber/gold — accents, selected states, highlights |
| `sand` | `#E7D4AC` | Cream/off-white — secondary containers, backgrounds |
| `lightBackground` | `#FFFFFF` | White — light mode surface |
| `darkBackground` | `#102626` | Deep teal-black — dark mode surface |
| `cardTeal` | `#163A3A` | Mid-teal — dark mode cards |
| `darkText` | `#173D3C` | Dark teal-grey — primary text |
| `secondaryText` | `#9DB5B0` | Muted teal — secondary/placeholder text |
| `border` | `#E6E6E6` | Light grey — dividers, borders |
| `success` | `#4CAF50` | Green — completed states |
| `warning` | `#FFB74D` | Amber — partial/warning states |
| `error` | `#D32F2F` | Red — error/destructive |

**Reference Image Alignment**: Deep teal (`#0B4B4A`) + gold (`#F4C928`) matches reference images perfectly. Cream/sand (`#E7D4AC`) provides the warm off-white background seen in reference images.

---

## 2. Header Pattern

**Current Implementation**: `FeaturePageShell` + `MujahidBottomNavigationBar`

**Header Pattern (from reference images)**:
- Full-width gradient teal background (`primary` → `primary` with 85% opacity)
- Mosque/crescent silhouette or decorative illustration at top-right
- Centered Arabic title in white, Cairo font, weight 700
- Back arrow at top-left (white)
- Optional decorative icon/badge at top-right

**Current Gap**: `FeaturePageShell` only provides bottom navigation — no header. Pages like `HomePage` build their own headers inline.

**Decision**: For Journey screens, we'll build a custom header matching reference images (gradient teal + mosque silhouette) since `FeaturePageShell` doesn't provide headers.

---

## 3. Card Style

**Current**: `CardThemeData` in `ThemeFactory` — rounded 20, white surface, subtle border, shadow

**Reference Image Style**:
- White/cream rounded cards (radius 16-20)
- Soft shadows: `0 4px 12px rgba(primary, 0.08)` + `0 6px 16px rgba(primary, 0.15)` for elevated
- Icon-in-circle treatment: 44-48px circles with `primary.withOpacity(0.12)` background, `primary` icon
- Subtle border: `border` color at 0.45 opacity
- Selected state: `primary` fill with `gold` border (2px), white text

**Current Gap**: Our cards are close but need icon-in-circle treatment and selected state styling to match reference images.

---

## 4. Progress Indicators

**Reference Image 5** (circular progress): Thick stroke ring, gradient fill, center label with percentage/count
**Reference Image 2** (linear progress): Thin bar (8-10px height), gradient fill, rounded caps
**Reference Image 3** (goal completion): Checkmark in circle, strikethrough text for completed

**Implementation Needed**:
- Circular progress: `CircularProgressIndicator` with `strokeWidth: 8-10`, `valueColor: AlwaysStoppedAnimation(gold)`, center label
- Linear progress: `LinearProgressIndicator` height 8-10, `borderRadius: 5`, gradient `LinearGradient([primary, primary.withOpacity(0.8)])`
- Goal checkmark: 24px circle, `success` fill for completed, `border` stroke for incomplete, trailing position

---

## 5. Bottom Navigation

**Current**: `MujahidBottomNavigationBar` — 5 tabs, center Quran button elevated, 96px height, surface background, top-radius 24, shadow

**Reference Alignment**: Matches reference images' floating bottom nav with elevated center action. Good as-is.

**Tabs**: Home, Settings, Prayer Companions, AI, Quran (center, elevated)

---

## 6. Typography Rhythm & Spacing

| Element | Font | Size | Weight | Line Height |
|---------|------|------|--------|-------------|
| Page Title (Header) | Cairo | 24-28 | 700 | 1.2-1.3 |
| Section Title | Cairo | 16-18 | 700 | 1.3 |
| Card Title | Cairo | 16-17 | 700 | 1.3 |
| Card Subtitle | Cairo | 13-14 | 500 | 1.4 |
| Body Text | Cairo | 14-16 | 500-600 | 1.5 |
| Caption/Label | Cairo | 10-12 | 500-700 | 1.3 |

**Spacing Scale**: 4, 8, 12, 16, 20, 24, 28, 32, 36, 40
- Card padding: 16-20
- Section gaps: 24-32
- Header bottom margin: 28-32
- Card internal spacing: 12-16

---

## 6. Decorative Motifs

**Reference Images**: Subtle geometric Islamic patterns used as:
- Top-right corner accents (mosque silhouette, geometric pattern)
- Background watermarks (very low opacity)
- Divider elements with gold accent

**Current Assets**: `AppAssets.logoEmblem`, `AppAssets.homeLight`, `AppAssets.homeDark`
**Need**: Mosque silhouette SVG, geometric pattern SVG for header backgrounds

---

## 7. Component Inventory (Reusable)

| Component | File | Status |
|-----------|------|--------|
| `FeaturePageShell` | `lib/shared/widgets/feature_page_shell.dart` | Provides bottom nav only |
| `MujahidBottomNavigationBar` | `lib/shared/widgets/mujahid_bottom_navigation_bar.dart` | ✅ Matches ref |
| Custom Header | **MISSING** | Need to create |
| Battle Card | **MISSING** | Need to create |
| Goal Tile | **MISSING** | Need to create |
| Progress Circular | **MISSING** | Need to create |
| Progress Linear | **MISSING** | Need to create |
| Header (with gradient + mosque) | **MISSING** | Need to create |

---

## 8. Screen-Specific Requirements

### A) Battle Selection (ref: image 01-battle 2.png)
- **Layout**: 2-column grid of 8 cards (not vertical list)
- **Card**: 44px icon circle, Arabic label, subtitle, teal accent color per card
- **Selected**: Teal fill + gold border (2px), white checkmark
- **Bottom CTA**: "ابدأ رحلتي" full-width button, enabled only when selected
- **Header**: "أريد أن..." + subtitle, gradient teal bg

### B) Journey Home (ref: images 02, 03, 05)
- **Header**: Gradient teal + mosque silhouette, battle name + day number
- **Battle Card**: Icon badge, name, motivational subtitle
- **Progress Summary**: "3 من 5" linear/circular progress
- **Goals List**: Cards with icon circle, title, subtitle, trailing checkmark
- **No**: 30-day challenge, streak/stats (out of scope)

---

## 8. Implementation Plan

1. **Create shared header component** (`journey_header.dart`) with gradient teal + mosque silhouette
2. **Update `BattleSelectionPage`** — 2-col grid, selected state, bottom CTA
3. **Update `JourneyHomePage`** — header, battle card, progress, goals list
4. **Wire static fake data** (no controller/logic yet)
4. **Run `flutter analyze` + tablet test**

---

*Document generated based on reference images and current codebase inspection.*