# Landscape product-step screens: Phase 1 report

Investigation only. No code was changed and no git command was run.

- **Figma:** file `egyp8Y2o5BtoJLo8SrcWrX`, page "TABLET Final Designs V5 (handover)", section `2780:1162` "B2. PRODUCT STEPS (V5)".
- **Canvas:** 1366 × 1024. The app's landscape scale is exactly 1 at that size (`landscape/landscape_metrics.dart:17-18`), so code values and Figma values compare directly.
- **Variables:** `get_variable_defs` returned `{}` for all 9 frames. The design uses no tokens, so the literal values below are the spec.
- **"Rendered":** measured from the real landscape widget at 1366 × 1024, in a copy of the app outside the repo. Section 7 lists what that render could not show.

File names used below, all under `lib/features/kiosk/`:

| Short name | File |
|---|---|
| land | `landscape/kiosk_product_customize_landscape.dart` |
| sheet | `screens/kiosk_product_customize_sheet.dart` |
| flow | `screens/kiosk_product_customize_step_flow.dart` |
| portrait | `screens/kiosk_customize_portrait_sheet.dart` |
| popup | `screens/kiosk_customize_choices_popup.dart` |

---

## 1. Code map

### Do portrait and landscape share a step controller?

**No.** Portrait does not use Navigator routes per step either.

- **Portrait:** the step lives in `ValueNotifier<int>` fields (`_stepIndex`, `_pageIndex`) plus a `_forward` flag, inside the private class `_KioskProductCustomizeStepScreenState` (flow:153, fields at flow:169-184). The methods are `_goToPage` flow:295, `_goToStep` flow:306, `_next` flow:313 and `_back` flow:332.
- **Landscape:** its own, simpler copy of the same idea in `_KioskProductCustomizeLandscapeScreenState` (land:167): `_stepIndex` land:176, `_furthestStep` land:177, `_goToStep` land:265, `_next` land:271, `_back` land:286. It has no pages and no direction flag.
- **What they do share:** the picks (`ProductProvider`), the group sorting (`domain/kiosk_customize_sections.dart`), the `_CustomizeStep` enum (flow:73) and the `_KioskCustomizeActions` mixin (sheet:783).

Portrait's controller cannot be reused as it is, because it is private to the portrait State. Its pattern can be copied into landscape without touching portrait.

### Where each part lives

| Part | Landscape today | Portrait counterpart (frozen) |
|---|---|---|
| Opening the flow | sheet:478-494, opaque `MaterialPageRoute` | `_KioskCustomizeRoute` sheet:528-578, see-through bottom sheet |
| State / step control | land:167-298 | flow:153-348 |
| Left product panel | `_LandscapeLeftColumn` land:425 | `_SheetProductHeader` portrait:608 |
| Step bar | `_LegacyStepProgressBar` flow:874, `_LegacyStepCircle` flow:937, `_LegacyStepConnector` flow:1015 | `_SheetStepBar` portrait:547 |
| Right panel / step switch | `_LandscapeRightPanel` land:536 | `_sheetStepBody`, inside the slide at portrait:150-196 |
| Group heading | `_landscapeGroupHeading` land:592 | `_SheetQuestionBlock` portrait:774 |
| Variation tile | `_LandscapeVariationStep` land:607 → `_DietaryCard` sheet:2467 | `_SheetOptionTile` portrait:1032 |
| Add-on tile, with and without photo | `_LandscapeAddOnsStep` land:738 → `_AddOnCard` sheet:3079 (same card for both) | `_SheetOptionTile` portrait:1032; photo or text grid chosen at portrait:267 |
| Counter on an add-on | `_CardQtyStepper` sheet:1697 | zones inside `_SheetOptionTile` portrait:1279-1280 |
| Cup / can card | `_LandscapeCupCanStep` land:909, `_LandscapeCupCanCard` land:1021 | `_SheetImageCard` portrait:1313 |
| Chosen-items row | `_LandscapeYourChoicesRow` land:1152 → `_ChoiceTile` flow:1443 | `_SheetChoiceTile` portrait:845 |
| PREVIOUS / NEXT / ADD bar | `_StepActionBar` flow:1041 → `KioskActionBar` `screens/kiosk_checkout_widgets.dart:766` | `_SheetFooter` portrait:1384 |
| "Your choices" pop-up | `_openChoicesPopup` land:1304, `_LandscapeChoicesModal` land:1351 | `_ChoicesPopup` popup:60 |
| "Remove this item?" pop-up | `showKioskDiscardChoicesDialog` `widgets/kiosk_remove_item_dialog.dart:71`, triggered by `widgets/kiosk_discard_guard.dart` | same dialog (sheet:693) |
| Landscape pop-up shell (available, not used here yet) | `landscape/widgets/landscape_popup.dart`; example in `landscape/widgets/landscape_cancel_dialog.dart` | none |

### How steps change today

| Where | Mechanism | Animation |
|---|---|---|
| Landscape, between steps | `ValueListenableBuilder` at land:387-396, then `switch (step)` at land:565 | **None, instant swap** |
| Landscape, opening the flow | route push, sheet:478-494 | App-wide page slide from the right, 250 ms, `easeOutCubic` / `easeInCubic` (`lib/theme/app_page_transitions.dart:16` and `_curved`) |
| Portrait, between steps | `AnimatedSwitcher` + `SlideTransition`, portrait:150-196 | 280 ms (portrait:18), `easeInOut`. Forward enters from the right, back enters from the left |
| Portrait, opening the flow | sheet:528-578 | Bottom to top, 300 ms, `easeOutCubic` |

---

## 2. Shared-widget risk list

`sheet`, `flow`, `portrait`, `popup` and `land` are one Dart library, so "private" widgets are visible to all of them.

| Widget | Who else uses it | Risk if edited |
|---|---|---|
| `_DietaryCard` sheet:2467 | Version A screen (sheet:2347, 2433) | **High** |
| `_AddOnCard` sheet:3079, `_CardQtyStepper` sheet:1697 | Version A screen (sheet:3021) | **High** |
| `_RadioDot` sheet:2707 | Version A cards (sheet:2691, 3649) | **High** |
| `_VesselImage` sheet:3732 | Portrait cup/can (portrait:1357), portrait pop-up (popup:192), Version A (sheet:3664) | **High** |
| `_QuantityStepper` sheet:1581, `_StepperButton` sheet:1636 | Version A header (sheet:1560) | **High** |
| `KioskActionBar`, `KioskCheckoutButton`, `KioskChromeSpec` | Built as the one bottom bar for every kiosk screen (comment above `kiosk_checkout_widgets.dart:766`) | **High** |
| `showKioskRemoveItemDialog` | Portrait cart and portrait close | **High** |
| `KioskAllergen.swatch` and icons, `domain/kiosk_allergen.dart` | Every screen that shows allergens | **High** |
| `ProductProvider` | Portrait, landscape, POS | **High** |
| `_StepActionBar` flow:1041, `_AllergenIconRow` flow:1103, `_ChoiceTile` flow:1443 | Only the wide fallback page in `flow` (flow:540, 613, 1211). The portrait sheet passes its own tile and footer | Medium |
| `_LegacyStep*` flow:874-1035 | Comment at flow:892 says only landscape mounts it; a search found no other caller | Low |
| `_Landscape*`, `_landscapeGroupHeading`, `_landscapeGridColumns`, pop-up helpers in `land` | Landscape only | None |

**Rule for Phase 2:** build new `_Landscape*` widgets and stop calling the shared cards. Do not restyle the shared ones.

**No safety net:** a search of `test/` found no test that mounts `KioskProductCustomizeLandscapeScreen`.

---

## 3. Per-screen diff tables

The frame parts that are identical on 03 to 07 are in table 3.0. Each screen's own table then lists what is specific to it, so read 3.0 together with it.

### 3.0 Common to 03, 04, 04a, 04b, 05, 06, 07

| Element | Current (file:line + value) | Figma value | Difference |
|---|---|---|---|
| Screen type | Full opaque page, sheet:481 | Sheet 1366 × 944 at y 80, top radius 40, over the menu with 50% black scrim | Page must become a sheet over the menu |
| Background | `KioskUI.pageBg` #F7F1DE, `widgets/kiosk_ui.dart:22` | #F7F1DE | Same |
| Leave button | `KioskBackButton` (‹), about 29 wide rendered, flow:919 | X in a 52.8 circle at (40, 28), border 2.4, icon 22.4 | Different icon, 1.8× larger |
| Step circles | 56.1, border 2.04, icons (bottle, +, cup), label under each, flow:937 | 52.8, border 2.4, **numbers** 1-2-3, Loew ExtraBold 25.6, no labels | Numbers instead of icons, no labels |
| Step colours | Filled #1E1E1E, upcoming #B9B5A6 | Filled #000000 with #FBF8EF number, upcoming black outline and black number | Darker, no grey state |
| Step line | 1.36 thick, stretches across the page, flow:1015 | 100 × 2.8 black, gap 19.2, bar centred | Short fixed line |
| Step count | One step per phase, at most 3, land:195-199 | "As many steps as there are option groups" (note `2794:2283`) | Several groups now share a step |
| Right area | Bordered box: #FBF8EF, border #B9B5A6, radius 15, pad 32, 754 × 696.4 rendered, land:91-93 | No box. Header at (480, 100), grid at (480, 176), 845.856 wide | Remove the box |
| Group title font | Loew ExtraBold 26, black, land:96, 592 | Loew ExtraBold 28.504, black | +2.5 |
| Group title text | Variation `name` only, land:645; size is always "Size" | A question, e.g. "Which size would you like?" | Landscape ignores `headingText`; portrait uses it (portrait:309) |
| OPTIONAL / REQUIRED pill | Missing | Both outlined: border 1.283 black, radius 31.711, pad 14.965 / 6.413, Loew Medium 15.392 | Add |
| Helper line | Missing | Swiss 721 Light 17.815, 4.988 below the title | Add |
| Photo (drinks) | 280 × 420 box, cover, radius 12, centred, land:67-68, 461 | 204 × 252 at (111, 81), image cropped | Smaller, moved |
| Left column | 500 wide, all text centred, land:54, 458 | 400 wide at x 40, text left-aligned | Narrower, left-aligned |
| Product name (drinks) | Loew ExtraBold 20, land:75 | Loew ExtraBold 27 at y 358 | +7 |
| Description | Swiss 721 Light 12, max 2 lines, land:77 | Swiss 721 Light 20, 3 lines shown | +8, third line |
| Product price | Missing | Loew ExtraBold 27.2 (drinks only) | Add |
| Product allergens | Own centred row under the photo, 30.24 discs with shadow, product allergens only, land:477-480 | 28 discs, 16 glyph, beside the name; change live with the chosen options | Move, flatten, make live |
| Product quantity − 1 + | Shown, land:525 | Not in any frame | Open question (section 5) |
| Chosen row position | One centred, side-scrolling line, land:511-523 | At (32, 545), 4 per row, wraps to 2 rows, pitch 100 × 122 | New layout |
| Chosen tile | Thumb 48, radius 9.75, border 1.13 black, image 39 | Thumb 65.52, radius 13.309, border 1.17 #CCC4B0, image 53.235 | Larger, softer outline |
| Chosen tile label | Loew Bold 10.5 uppercase | Loew Medium 14.332 uppercase, line 1.05 | Larger, lighter |
| Chosen tile × | Black 16.5 circle, white ×; also on an optional milk, land:1256 | Cream 22.522 circle, #CCC4B0 border; none on milk, size or cup | New style and rule |
| Chosen tile count | Black 16.5 circle, top-left | Cream 24.96 circle, bottom-right, Loew Bold 14.682 | New style and corner |
| Empty tile | Dashed #B9B5A6 1.13, "+" 21, first label "VARIATION" | Dashed #B9B5A6 1.536, "+" 28.665, label #8C877A, e.g. "ADD-ONS" | Size and wording |
| Footer buttons | 614.7 × 73.6, gap 6.43, radius 8.8 rendered | 637 × 76, gap 12, radius 15.933, at x 40 and 689 | Size, gap, radius |
| Left button | CANCEL ITEM, leaves the product, border 2.34, flow:1072 | PREVIOUS, one step back, border 2, Loew Bold 22 | **Behaviour and label** |
| Primary button | Loew ExtraBold 21.03, #FAF9F5 on black | Loew ExtraBold 22, #FBF8EF on black | Small |
| Disabled primary | Black at 25%, flow:1086 | Not drawn. Note `2794:2295`: "wakes up after a choice" | Keep current rule |

### 3.1 Frame 03: pick your milk (`2780:1165`)

| Element | Current (file:line + value) | Figma value | Difference |
|---|---|---|---|
| Grid | One side-scrolling row; the 5th milk is cut off, land:660 | 3 columns × 2 rows, gap 9.976 | New grid |
| Tile size | 139 × 139, gap 14, land:106-107 | 275.064 × 117.579 | Wide and short |
| Radius | 15.2 rendered | 16.034 | +0.8 |
| Padding | Image slot on top, text at the bottom | 30.642 sides, 11.402 bottom, text gap 2.85 | New layout |
| Name | Loew Bold 11.09, UPPERCASE, black | Loew ExtraBold 16.39, normal case | Larger, normal case |
| Price | Loew Bold 10.35, black, "€ +0.70" | Swiss 721 Light 14.252, #595959, "+ €0.70" | Font, colour, format |
| Idle style | Border 1.52 #B9B5A6, bg #FBF8EF | Border 1.069 #DED6C2, bg #FBF8EF | Lighter |
| Selected style | Black border plus filled radio dot | Black border 1.425, no radio | Remove radio |
| Allergens on tile | Missing | 22.803 discs, gap 3.563, top 75.54 | Add |
| Pill and helper | Missing | OPTIONAL, "Choose up to 1" | Add |
| Button | NEXT, no price, flow:1066 | "NEXT €6.00" | Add price |
| Chosen row | Three empty tiles | REGULAR MILK filled, then ADD-ONS and CUP OR CAN empty | Default milk shown although it has no tile |

### 3.2 Frame 04: extras without photos (`2780:1434`)

| Element | Current (file:line + value) | Figma value | Difference |
|---|---|---|---|
| Grid | **4** columns rendered (comment at land:109-113 says 5), gap 5.4 | 3 columns × 5 rows, gap 9.976 | Columns and gap |
| Tile size | 167.95 × 167.95 rendered | 275.064 × 117.579 | Wide and short |
| Fit | 4th row is cut off, so it scrolls | All 14 tiles fit | Follows from the tile size |
| Radius | 18.4 rendered | 16.034 | −2.4 |
| Name | Loew Medium 13.12, UPPERCASE, sheet:3178 | Loew ExtraBold 16.39, normal case | Weight, size, case |
| Price | Swiss 721 Light 12.25, black, "€ +1.50", sheet:3168 | Swiss 721 Light 14.252, #595959, "+ €1.50" | Size, colour, format |
| Idle border | 1.84 #B9B5A6 | 1.069 #DED6C2 | Lighter |
| Selected border | 2.33 black | 1.425 black | Thinner |
| Count | Large "1" between two 42 boxes, font 32.66 | Black 22.803 badge at (256.54, −6.41), Loew Bold 12.827 #FBF8EF | Move to a corner badge |
| − and + | 42 × 42 boxes in the card, sheet:1697 | Plain 15.677 signs in full-height side zones, 39.193 wide | New control |
| Allergens on tile | Missing | 22.803 discs under the price | Add |
| Pill and helper | Missing | OPTIONAL, "Choose as many as you like. Each portion is charged." | Add |
| Button | NEXT, no price | "NEXT €9.60" | Add price |

### 3.3 Frame 04a: extras with photos (`2780:1698`)

| Element | Current (file:line + value) | Figma value | Difference |
|---|---|---|---|
| Which layout | Same square card with or without photos | Separate photo tile when the group has photos (note `2794:2289`) | Add a photo/text switch; portrait has the rule at portrait:267 |
| Grid | 4 columns, gap 5.4 | 4 columns, gap 9.976 | Gap only |
| Tile size | 167.95 × 167.95 rendered | 203.804 × 149.646 | Wider, shorter |
| Radius | 18.4 | 16.034 | −2.4 |
| Photo | Fills the space left above the name | 106.89 × 67.697 at (48.46, 7.13), multiply blend | Fixed size and blend |
| Text block | Below the photo | Top 76.25, pad-top 7.126, gap 2.138, sides 6.413 | Fixed position |
| Name | Loew Medium 13.12, UPPERCASE | Loew ExtraBold 14.252, normal case | Weight, case |
| Price | Swiss 721 Light 12.25, black | Swiss 721 Light 14.252, #595959 | Size, colour |
| Selected style | Border 2.33, boxed − 1 + | Border 1.425, badge at (185.28, −6.41), side zones 42.756, signs at top 66.98 | New control |
| Allergens on tile | Missing | 19.953 discs, 11.4 glyph | Add |
| Pill, helper, button | As 3.2 | As 3.2 | As 3.2 |

### 3.4 Frame 04b: more than 7 choices (`2780:1962`)

| Element | Current (file:line + value) | Figma value | Difference |
|---|---|---|---|
| Tiles before "+N" | 5, then "+N", land:1171, 1181 | 7, then "+N" (note `2794:2292`) | +2 |
| Rows | 1 | 2 rows of 4 | New layout |
| "+N" tile | Black, cream text Loew ExtraBold 18 | Cream, #CCC4B0 border, black Loew ExtraBold 22.522, label MORE | Inverted colours |
| Count badge | From 2 portions | From 2 portions | Rule matches, style differs (3.0) |
| Product allergens | Do not change with picks | A soy disc appears because of a pick | Make live |
| Grid, tiles, pill, selected style | As 3.2 | As 3.2, 10 selected | As 3.2 |
| Button | NEXT, no price | "NEXT €27.60" | Add price |

### 3.5 Frame 05: cup or can (`2780:2234`)

| Element | Current (file:line + value) | Figma value | Difference |
|---|---|---|---|
| Grid | **Cards stack vertically** (rendered at y 222.5 and 501.8) | 2 side by side, gap 9.976 | Visible bug: two 372-wide cards do not fit the 690 panel |
| Card size | 372.08 × 267.46 | 417.584 × 306.418 | Larger |
| Radius | 9.48, land:1056 | 16.034 | +6.6 |
| Cup image | 84.64 × 115.17, land:1054-1055 | 138.957 × 189.195 | 1.6× larger |
| Can image | 52.48 × 143.37 | 78.386 × 213.78 | 1.5× larger |
| Label | "CUP", Loew Bold 9.48, tracking 1.14 | "Cup", Loew Bold 19.953, gap 17.102 above | 2× larger, normal case |
| Idle border | 1.0 #E2D9C8 | 1.069 #DED6C2 | Colour |
| Selected border | 1.354 #0D0D0D | 1.425 black | Small |
| Radio | 12.19 at top/right 14, land:1125-1127 | 18.528 at (387.65, 11.4) | Larger |
| Title | "Cup or can" (group name), land:944 | "Would you like it in CUP or in CAN?" | Use `headingText` |
| Pill and helper | Missing | REQUIRED, "Choose 1" | Add |
| Button | "ADD TO CART  €17.80" (sample picks), 25% black until chosen | "ADD TO ORDER €9.60", wakes up after a choice | Wording; `add_to_order` is not in `assets/language/en.json` |
| Chosen row | As 3.0 | As 3.0, CUP OR CAN not yet chosen or filled without × | As 3.0 |

### 3.6 Frame 06: poffertjes size (`2780:2494`)

| Element | Current (file:line + value) | Figma value | Difference |
|---|---|---|---|
| Photo | Same 280 × 420 portrait box | 400 × 300 at (40, 81) | Food needs a wide photo slot |
| Name | Loew ExtraBold 20, centred | Loew ExtraBold 24 at (40, 399) | Not the 27 used for drinks |
| Allergens | Under the photo | Own row 38 below the name: egg, wheat, dairy, soy | Position |
| Description | Swiss 721 Light 12 | Swiss 721 Light 20, 76 below the name | Size, position |
| Product price | Missing | Missing | Same, but see section 5 |
| Title | "Size", always | "Which size would you like?" | Use `headingText` |
| Grid and tile | One row of 139 × 139 squares | 3 columns, 275.064 × 117.579, radius 16.034 | As 3.1 |
| Name and price on tile | Loew Bold 11.09 uppercase; price blank at €0 | Loew ExtraBold 16.39; "Included" at €0, "+ €2.75", "+ €4.50" | Add "Included" |
| Selected style | Black border plus radio | Black border 1.425, no radio | Remove radio |
| Pill and helper | Missing | REQUIRED, "Choose 1" | Add |
| Button | NEXT, grey until a size is chosen | "NEXT", **no price** | Matches today, but conflicts with 03 and 04 |
| Chosen row | "SMALL (10 PCS)" | "SMALL 10 PCS" at y 551, then ADD-ONS empty | Brackets, position |

### 3.7 Frame 07: poffertjes toppings (`2780:2741`)

| Element | Current (file:line + value) | Figma value | Difference |
|---|---|---|---|
| Left panel | As 3.6 | As 3.6 | As 3.6 |
| Title | Group heading or name | "Would you like to add toppings?" | Back-office text |
| Grid | 4 columns of 167.95 squares | 3 columns, 15 text tiles of 275.064 × 117.579 | As 3.2 |
| Tile type, borders, selected style | As 3.2 | As 3.2 ("Looks and works just like the extras", note `2794:2301`) | As 3.2 |
| Pill and helper | Missing | OPTIONAL, same helper as 04 | Add |
| Button | "ADD TO CART  €8.00" (sample price) | "ADD TO ORDER", **no price** | Wording; price conflicts with 05 |
| Chosen row | As 3.0 | As 3.0 | As 3.0 |

### 3.8 Frame 04c: "Your choices" pop-up (`2802:2263`, card `2802:2827`)

| Element | Current (file:line + value) | Figma value | Difference |
|---|---|---|---|
| Card | 657.08 × 744.19, land:1316-1317 | 640 × 785 at (363, 120) | Size |
| Card style | #FBF8EF, border 1.897 #0D0D0D, radius 9.486, shadow, land:1398-1408 | #FBF8EF, no border, radius 24, no shadow | Match the landscape pop-up shell |
| Back button | 44.585 | 50.89 circle, border 2.89 | Larger |
| Title | Loew ExtraBold 26 | Loew ExtraBold 26, #0D0D0D | Same |
| Section label | Loew ExtraBold 12.65 | Loew ExtraBold 14 ("Milk:", "Add-ons (10):", "Cup or can:") | Size |
| Row | #FAF9F7, border .949, radius 7.589, land:1778 | 544 × 70, #FFFFFF, border 1 #DED8C6, radius 12, gap 8 | Whiter, rounder, taller |
| Row thumb | 37.945 white, image 31.621 | 48, #FBF8EF, border 1 #DED8C6, radius 8, image 40 | Larger |
| Row name | Loew Bold 12.65; variations in UPPERCASE | Loew Bold 16, normal case | Size, case |
| Row price | Swiss 721 Light 10.75 #6B6B6B | Swiss 721 Light 14 #73736E | Size, colour |
| − and + | 26 × 26, radius 6, digit 13, land:1579-1602 | 47.27 × 35.06, radius 4.73, digit Loew ExtraBold 24 | Much larger |
| Count of 1 | Outline trash 18 and "1", **no plus**, land:1617-1622 | Solid trash 15.76 × 24.26, "1", and plus | Add the plus |
| CHANGE / CHOOSE | White, border .791, radius 5.059, Loew Bold 11.38 | 93 × 35, #FBF8EF, border 1.5 #0D0D0D, radius 6, Loew Bold 13 | Larger |
| Not chosen text | Loew Bold 12.65 #8C877A, land:1693 | "Not chosen yet", Loew Bold 16 #73736E | Size, colour |
| Divider | 1.265 #DED9C7, margin 14, land:1762 | 1 #DED8C6, 8 above and below | Tighter |
| Scrollbar | 5 wide with track, land:1900 | 4 × 180 black, radius 2, no track, at x 975 (outside the rows) | Move, no track |
| Bottom fade | 70 | 70 | Same |
| DONE | Height 79.684, radius 9.486, Loew ExtraBold 17, shadow, land:1861-1877 | 544 × 60, #0D0D0D, radius 10, Loew Bold 16 white, no shadow | Smaller, flat |
| Opening | Black 50%, 160 ms fade, land:1305 | Overlay over the whole screen | Use the 300 ms shell for consistency |

### 3.9 Frame 04d: "Remove this item?" pop-up (`2802:2994`, card `2802:3266`)

| Element | Current (file:line + value) | Figma value | Difference |
|---|---|---|---|
| Widget | Shared portrait dialog, `widgets/kiosk_remove_item_dialog.dart:71` | Same shape as B-04 "Cancel your order?" | Build on `landscape_popup.dart`, leave the shared dialog alone |
| Card | 711.1 × 457.3 rendered, radius 48 × scale, shadow | 640 × 246 at (363, 389), #FBF8EF, radius 24 | About half the height |
| Background | Blurred `KioskScrim` | Black 50%, no blur | Remove blur |
| Icon | Black circle with trash | None | Remove |
| Title | "DISCARD CHOICES?" small, product name large | "Remove this item?", Loew ExtraBold 26 #0D0D0D, top 40 | New text and style |
| Body | "All your choices for this item will be lost.", Loew Regular | "Your choices for Iced Strawberry Latte will be lost.", Swiss 721 Light 18 #73736E, top 96 | New text and font |
| Left button | KEEP EDITING, outlined, **keeps** | REMOVE, outlined 2 #0D0D0D, 266 × 60, **removes** | **Sides are swapped** |
| Right button | DISCARD, black, **discards** | KEEP ITEM, #0D0D0D, white text, 262 × 60, **keeps** | **Sides are swapped** |
| Button style | Loew 800 / 700 with tracking | Loew Bold 16, radius 10, gap 16, row at (48, 146) | New style |
| Close X | None | None | Same. `LandscapePopupCard` always draws one, so it needs an opt-out |
| When it opens | Only if picks changed, `widgets/kiosk_discard_guard.dart` | Same (note `2802:3474`) | Matches |
| Tap outside | Keeps | Same as KEEP ITEM | Matches |

---

## 4. Asset list

| Asset | Status | Where |
|---|---|---|
| Cup render | Have, 500 × 680 | `assets/image/cup.png` |
| Can render | Have, 310 × 848 | `assets/image/can.png` |
| Close X | Have | `assets/svg/kiosk_sheet_close.svg` |
| Plus / minus signs | Have | `assets/svg/kiosk_sheet_plus.svg`, `kiosk_sheet_minus.svg` |
| Small × on chosen tiles | Have | `assets/svg/kiosk_sheet_chip_x.svg` |
| Radio on / off | Have | `assets/svg/kiosk_sheet_radio_on.svg`, `kiosk_sheet_radio_off.svg` |
| Pop-up back circle, chevron, trash | Have | `assets/svg/kiosk_choices_back_circle.svg`, `kiosk_choices_chevron.svg`, `kiosk_choices_trash.svg` |
| Allergen icons (egg, gluten, milk, nuts, soy) | Have, two sets | `assets/svg/allergen_*.svg`, `assets/svg/landscape_allergen_*.svg` |
| Product photos (strawberry latte, poffertjes) | Back-office data, do not bundle | Product image |
| Size, milk and topping photos | Back-office data, do not bundle | Option image |
| Regular milk carton | Back-office data, only if regular milk is stored as an option | See section 5 |

**Nothing has to be exported to start Phase 2.** The allergen circle colours differ slightly from Figma:

| Allergen | App (`domain/kiosk_allergen.dart:34-58`) | Figma |
|---|---|---|
| Egg | #E8994A | #E28F3D |
| Gluten | #E07B4F | #D36140 |
| Milk | #774636 | #8B5E3C |
| Nuts | #C25757 | #C24F53 |
| Soy | #469653 | #529B58 |

That colour is shared with portrait, so landscape needs its own map if it must match.

---

## 5. Blockers and open questions

Nothing blocks the layout work. These need an answer first or during Phase 2.

**"CONFIRM WITH MARIA" (from the Figma notes)**

1. **06**, note `2794:2298`: "Is size its own step, or part of the product? What do poffertjes cost to start with?"
2. **07**, note `2794:2301`: "Allergens per topping. Toppings still without a photo need one before this can go live."

**"CONFIRM WITH AMIR"**

3. **04a**, note `2794:2289`: "Can photos go on or off per option, or only per group?" Portrait decides per group today (portrait:267).

**Found while comparing**

4. **Does the order panel stay visible?** Note `2794:2283` says it does. The frames show a full-width sheet with the scrim covering it. The tables follow the frames.
5. **Price on 06 and 07:** the left panel and the buttons show no price, unlike the drinks. This may only be waiting on question 1. Suggested: always show the price.
6. **Product quantity:** no frame has the − 1 + stepper. Removing it means a guest can no longer set the quantity on this screen. Is that intended?
7. **Regular milk:** the note says it is included and has no tile, yet it shows as a chosen square. The app only shows stored picks, so it needs a rule or back-office data.
8. **PREVIOUS on step 1:** not described. Portrait closes the product, asking first if there are picks (flow:332). Suggested: the same.
9. **Number of steps:** the note says one per option group. Portrait gives each group its own page, but its step bar counts phases (portrait:97).
10. **Wording:** "ADD TO ORDER" in Figma, "ADD TO CART" in the app. It needs a new translation key.
11. **Remove pop-up:** the note on 03 still says the tablet has no such pop-up, but 04d now exists. This report treats 04d as current.

---

## 6. Recommended Phase 2 approach

**Keep one route and slide only the right side.** Do not make one route per step: the picks, the chosen row, the step bar and the "Remove this item?" check all belong to one screen.

1. **Add the missing state to landscape.** In `_KioskProductCustomizeLandscapeScreenState`, add a page list (one option group per page), `_pageIndex` and `_forward`. Copy the rules from flow:275-348; do not move or edit them there.
2. **Animate the step body.** Replace the instant swap at land:387-396 with `ClipRect` > `AnimatedSwitcher` > `SlideTransition`, keyed by page, as in portrait:150-196. Use portrait's 280 ms `easeInOut`. NEXT enters from the right; PREVIOUS is the mirror.
3. **Keep the rest still.** The left panel, step bar, close button and footer stay fixed.
4. **Set the direction in one place.** Set `_forward` in `_goToPage`, so step-bar taps, chosen squares and CHANGE / CHOOSE all slide the right way.
5. **Guard fast taps.** Ignore NEXT and PREVIOUS while a slide is running, so a double tap cannot skip a step.
6. **Change the route.** Open landscape with its own see-through route (menu visible, 50% scrim, slide up). Leave `_KioskCustomizeRoute` as it is.
7. **Build new landscape widgets** for the tile, photo tile, cup/can card, chosen square, header, step bar and footer. Put the Figma numbers in `_LandscapeCustomizeSpec`.
8. **Build both pop-ups on `landscape_popup.dart`.** Add an optional close button there, and check the language and cancel pop-ups still look the same.

**Suggested order:** state and tests → sheet route and fixed parts → tiles (03, 04, 06, 07) → photo tiles and cup/can (04a, 05) → chosen row (04b) → pop-ups (04c, 04d) → slide.

**Also worth fixing in landscape, with care**

- The × on a chosen add-on calls `addAddOn(false, i)` directly (land:1294). The portrait pop-up uses `kioskRemoveAddOn` (popup:232), which lives in `domain/kiosk_addon_removal.dart`.
- Landscape is not wrapped in `KioskCustomizeExperienceHost` (sheet:481-493), so it misses the live menu and allergen refresh portrait gets.

**Checks to add**

- A test that mounts the landscape screen at 1366 × 1024 and asserts 3 text columns, 4 photo columns and cup/can side by side.
- A test for slide direction and for picks surviving PREVIOUS.
- Portrait golden and layout tests run before and after, with the same results.

---

## 7. Not verified

- **No real device or emulator.** No Android emulator tool was found and no iOS simulator was booted. A wireless iPhone, macOS and Chrome were listed but not used. The current screens were rendered with Flutter's test renderer at 1366 × 1024 and opened for: milk, extras, cup/can, poffertjes size, poffertjes toppings, "Your choices" and the discard dialog.
- **Limits of that render.** It used sample products, with no product or option photos, no allergens, no Material icons and no translation file (so raw keys such as `CANCEL_ITEM` appear). The current look of photo tiles (04a) and allergen discs is **code-only, not verified by render**.
- **Figma views.** 03, 04c and 04d were viewed as full frames. 04, 04a, 04b, 05, 06 and 07 were viewed as the sheet layer only.
- **04c values** were read from the node properties with a read-only script, not from `get_design_context`.
- **Other tablet sizes.** Only 1366 × 1024 was measured.
- **Long translations** (Dutch and others) in the new tiles and buttons.
- **Back-office data.** Not checked: whether real products have `headingText`, option photos, option allergens or a stored "Regular milk".
- **Allergen artwork.** The two SVG sets were found but not compared shape by shape with Figma.
- **Cup and can images** were not compared pixel by pixel with the Figma renders.
- **The existing test suite** was not run.
