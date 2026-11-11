# Visual research and implementation register · 10 November 2026

Mobile starts with the customer's next decision: search, choose a room, then review its server quote. Operations needs stable visual anchors for repeatedly scanning values, current branch and available actions. Keep the equipment illustrations, local type and original wordmark. Use accent primarily for interaction and operational exceptions.

## Reference board

Links are references for review. No third-party artwork was incorporated. The first two images were inspected directly in the browser. The remaining entries are inspected public guidance or examples, with decisions inferred for PlaySpot.

| Reference | Element and useful property | PlaySpot application and boundary |
|---|---|---|
| [Shakuro hotel booking concept](https://cdn.dribbble.com/userupload/45193487/file/still-0357b7b9e69bf03db3a88d912c5c5c06.png) | One wide, high-contrast action under the main content | Give discovery search a distinct full-width surface. Omit promotional collage and travel copy. |
| [Carbon narrow table example](https://cdn.carbondesignsystem.com/cxp-prod-payload-cms/datatable-alignment-narrow-1.png) | Figures align in a quiet column beside a denser working table | Align live metrics and boost the value size. Retain equipment illustrations for identifying stations. |
| [Carbon data table](https://carbondesignsystem.com/components/data-table/usage/) | Shared gutters establish relationships between values | Anchor KPI labels to the same edge as values. Avoid squeezing text to fit a fixed desktop grid. |
| [Carbon tag](https://carbondesignsystem.com/components/tag/usage/) | Selection, dismissal and read-only tags have different affordances | Room filters get a check mark while occupancy remains a status label. Keep status and payment separate. |
| [GOV.UK summary lists](https://design-system.service.gov.uk/components/summary-list/) | Repeated label/value rhythm supports comparison | Candidate for the session bill. Preserve unavailable amounts as unavailable. |
| [Checkboxes](https://design-system.service.gov.uk/components/checkboxes/) | Multiple independent values can be chosen and removed | Categories remain optional multi-select with native FilterChip semantics. Skip large form-style boxes on Home. |
| [Radios](https://design-system.service.gov.uk/components/radios/) | One selected option defines an exclusive choice | Use exclusive ChoiceChips for occupancy filters. Do not apply to multi-select discovery. |
| [Accordion](https://design-system.service.gov.uk/components/accordion/) | Descriptive headers locate expandable content | Group guidance rows by topic, with one heading per group. Keep content revealed for matches. |
| [Details](https://design-system.service.gov.uk/components/details/) | Secondary guidance can occupy less space until requested | Keep help instructions expandable. Critical prices, deposits and confirmations stay visible. |
| [Tabs](https://design-system.service.gov.uk/components/tabs/) | Experienced operators can switch among related views | Candidate for comparing stable views. Do not turn a changing list of activities into page tabs. |
| [Error summary](https://design-system.service.gov.uk/components/error-summary/) | Associate each message with the input requiring correction | Review proof and destination errors in booking. An uncertain payment needs receipt recovery, not resubmission. |
| [NN/g recognition and recall](https://www.nngroup.com/articles/recognition-and-recall/) | Visible options reduce recall | Retain names and group headings; remove the misleading sliders icon that opened search. |
| [Flutter themes](https://docs.flutter.dev/cookbook/design/themes) | Component defaults and named scheme roles inherit through the widget tree | Read surface, foreground and label styles at render time in live metrics. Switch themes once route coverage is validated. |
| [WCAG 2.2](https://www.w3.org/TR/WCAG22/) | Contrast, reflow and visible focus are independent checks | Target 4.5:1 for ordinary text and 3:1 for essential boundaries. Native buttons and chips supply focus/selection. |

Figma Community was blocked by robots. Behance returned 403. Mobbin exposed its public landing page, and Material 3 its JavaScript-only landing page. No gated screen library was reviewed. Existing bundled Tajawal carries OFL in the Mobile assets directory. Use its Arabic and Latin glyphs for longer operational labels. Keep Orbitron on the splash and existing brand elements.

## Prioritized issue register

| Screen | Observed issue and impact | Correction | Priority / status |
|---|---|---|---|
| Live Operations | At 1280px, tiny counts sit inside three individually decorated boxes; action dominates counts | One aligned strip, scalable values, wrap by available width. Native exclusive filters show a check independent of color | High / implemented |
| Mobile Home | Search competes with glass controls; sliders imply a separate filter action | A 48px-minimum tonal search button using the existing search route | High / implemented |
| Mobile discovery | Narrow tiles uppercase long activity names and use repeated controller icons | Render original names on natural-width multi-select chips | High / implemented |
| Knowledge | Identical book icons and repeated topic subtitles use space on every row | One heading per visible topic with disclosure rows underneath | Medium / implemented |
| Both app roots | Dashboard specifies only a dark theme; Mobile forces dark. Numerous nested widgets use fixed dark surfaces and white text | Introduce coordinated semantic tokens by route, then test persisted System/Light/Dark through relaunch and overlays | High / open |
| Manage Session, bookings and cashier | Currency, unavailable data and live elapsed/remaining information need legible hierarchy across widths | Capture representative actual states before changing receipt presentation | High / open |

Changes use existing callbacks, authorization paths, localized data and server totals. Search surface #D0F4F2 and ink #12383C; 12px radius; 16px type; native focus and ripple. The desktop strip uses current ThemeData labelLarge/titleLarge, tabular figures, 16px inset and natural wrapping on narrow layouts. These are the initial components of the redesign.
