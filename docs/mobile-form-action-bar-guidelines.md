# Mobile Form Action Bar Guidelines

Practical rules for positioning primary/secondary action buttons (e.g., **Uložit / Zavřít**) on form screens in **Deník ZZA**, especially on narrow mobile viewports (`AppBreakpoints.isMobile(width)` / `isNarrow`).

Reference implementation: [new_record_page.dart](../lib/screens2/new_record/new_record_page.dart).

## 1. Sticky `bottomNavigationBar` vs. Inline Buttons

| Situation | Pattern | Why |
| :--- | :--- | :--- |
| Desktop (`!isNarrow`) | Sticky `Scaffold.bottomNavigationBar` (`Row`) | Plenty of vertical space; actions stay anchored. |
| Mobile (`isNarrow`), keyboard closed (`viewInsets.bottom == 0`) | Sticky `Scaffold.bottomNavigationBar` (`Column`) | Keeps primary action reachable without scrolling past long content or expanded reference history. |
| Mobile (`isNarrow`), keyboard open (`viewInsets.bottom > 0`) | Hide sticky bar (`null`), render inline at the end of `SingleChildScrollView` | Prevents stacked buttons (~130–140 dp) from eating a third of the remaining IME viewport. Actions remain reachable by scrolling without dismissing the keyboard. |
| Very short forms (fit completely on `360×640` with zero scroll) | Inline at end of form | Avoids permanent chrome when everything is already visible. |

**Invariant:** Never render both sticky and inline action buttons at the same time. Drive both from a single boolean:

```dart
final isKeyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
final showStickyActionBar = !isNarrow || !isKeyboardVisible;
```

## 2. Soft Keyboard (IME) Detection

- Always use `MediaQuery.viewInsetsOf(context).bottom > 0`.
- Do **not** use `MediaQuery.of(context).viewInsets.bottom`, which triggers unnecessary rebuilds on unrelated `MediaQuery` changes.
- **Nested `Scaffold` pitfall:** An ancestor `Scaffold` with the default `resizeToAvoidBottomInset: true` consumes `viewInsets.bottom` and passes `0.0` to its `body`, breaking `MediaQuery.viewInsetsOf(context).bottom > 0` inside child screens (e.g., `DevBannerWrapper` must set `resizeToAvoidBottomInset: false`).

## 3. `Column` vs. `Row` on Narrow Screens

- On `isNarrow` with longer Czech labels (e.g., **Uložit do deníku**): stack buttons vertically (`Column` with `crossAxisAlignment: CrossAxisAlignment.stretch`, primary action on top, secondary below). This matches `lib/screens2/participant_detail.dart` and avoids truncated labels on 360 dp widths or at `textScaleFactor: 1.3`.
- On `isNarrow` with short labels (e.g., **Zrušit / Uložit změny**): a horizontal `Row` can still fit cleanly, as in `lib/screens2/participant_edit_page.dart`.
- On desktop (`!isNarrow`): keep horizontal `Row` layout with secondary action on the left and primary on the right.

## 4. `SafeArea`, Padding & Visual Separation

- Wrap sticky and inline mobile action bars in `SafeArea(top: false)` so gesture navigation bars / home indicators never clip the bottom button.
- Use `AppSpacing.*` tokens for outer padding (tighter on narrow screens: `AppSpacing.m` horizontal, `AppSpacing.xs` top, `AppSpacing.s` bottom; desktop keeps `AppSpacing.xl`).
- Visually separate the sticky action bar from scrolled content using the container background (`AppColors.greyBackground`) and border (`AppColors.greyBorder`), matching `NewRecordActionButtons`.

## 5. When to Use Accordion or Bottom Sheet for Reference History

Do **not** cap list height with magic pixel constants (e.g., `530.0`, `650.0`) or nest scrollable lists inside `SingleChildScrollView`. Keep history readable with `NeverScrollableScrollPhysics()` inside the page scroll, or switch to another clinical/EHR pattern when reference content grows large:

- **Accordion / ExpansionPanel**: Best when reference history is secondary to data entry and the user only expands it occasionally.
- **Bottom Sheet / Modal**: Best for long read-only timelines (dozens of records) where inline expansion would overwhelm the form.
