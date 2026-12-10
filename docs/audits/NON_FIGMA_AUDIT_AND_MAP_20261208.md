# PlaySpot Non-Figma Audit, Token Delta, Business Map, Screen Inventory & State Matrix

**Repository:** `playspot_V2` (`dev` @ `44c7065dda497c423c372f3c3e7f2ba8db6fd22f`, Draft branch: `fix/theme-token-delta-accent`)
**Date:** 2026-12-08
**Scope:** Non-Figma codebase, UI screenshot audit (`390x844`, `Locale('ar')`, Light & Dark), accent token delta (`#4338CA` light / `#6366F1` dark), full business map, screen inventory, state matrix, and palette mismatch analysis. Zero Figma MCP calls executed; zero app/test files modified.

---

## 7.1 Screenshot Coverage (`390x844` Arabic Light & Dark) & Step 1.0 UI Audit

### Captured Screen Coverage (34 views × 2 modes = 68 renders)

Rendered via temporary widget-test harness (subsequently removed; repo stays clean) against real `AppTheme.buildLight(fontFamily: 'Tajawal')` and `AppTheme.buildDark(fontFamily: 'Tajawal')`, `Locale('ar')`, `assets/lang/ar.json`, `390x844`:

1. `01_splash` (`SplashScreen`, `/`)
2. `02_onboarding` (`OnBoardingPage`, `/onboarding`)
3. `03_sign_in` (`SignInScreen`, `/signIn`)
4. `04_sign_up` (`SignUpScreen`, `/signUp`)
5. `05_verify_otp` (`OTPVerificationScreen`, `/verifySignupOTP`)
6. `06_complete_profile` (`CompleteProfileScreen`, `/complete-profile`)
7. `07_banned_account` (`BannedAccountScreen`, `/banned-account`)
8. `08_maintenance` (`MaintenanceScreen`, `/maintenance`)
9. `09_force_update` (`ForceUpdateScreen`, `/force-update`)
10. `10_home` (`MainScreen(initialIndex: 0)` / `HomeScreen`, `/home`)
11. `11_search_lounges` (`SearchScreen`, `/searchScreen`)
12. `12_lounge_details` (`LoungeDetailsScreen`, `/loungeDetails`)
13. `13_room_details` (`RoomDetailsScreen`, `/roomDetails/:roomId` — delegates to `LoungeDetailsScreen`)
14. `14_all_reviews` (`AllReviewsScreen`, `/allReviews`)
15. `15_booking` (`BookingScreen`, `/booking`)
16. `16_checkout` (`CheckoutScreen`, `/checkout`)
17. `17_payment_transfer_sheet` (`VodafoneCashBottomSheet`, modal sheet on checkout)
18. `18_booking_confirmed_dialog` (`BookingConfirmedDialog`, dialog after checkout)
19. `19_active_session` (`ActiveSessionScreen`, `/activeSession`)
20. `20_my_bookings` (`MyBookingsScreen`, `/myBookings` & `/booking-details/:id`)
21. `21_profile` (`MainScreen(initialIndex: 2)` / `ProfileScreen`)
22. `22_edit_profile` (`EditProfileScreen`, `/editProfile`)
23. `23_favorites` (`FavoritesScreen`, `/favorites`)
24. `24_redeem_points` (`RedeemPointsScreen`, `/redeemPoints`)
25. `25_points_history` (`PointsHistoryScreen`, `/pointsHistory`)
26. `26_my_vouchers` (`MyVouchersScreen`, `/myVouchers`)
27. `27_notifications` (`NotificationsScreen`, `/notifications`)
28. `28_notification_settings` (`NotificationSettingsScreen`, `/notification-settings`)
29. `29_terms_and_conditions` (`TermsAndConditionsScreen`, `/terms-and-conditions`)
30. `30_help_support` (`HelpSupportScreen`, `/help-support`)
31. `31_tournaments_feed` (`TournamentsFeedScreen`, `/tournaments`)
32. `32_tournament_details` (`TournamentDetailsScreen`, `/tournaments/:id`)
33. `33_tournament_match` (`TournamentMatchScreen`, `/tournaments/:id/match/:matchId`)
34. `34_tournament_history` (`TournamentHistoryScreen`, `/tournaments-history`)

### Figma 13-Frame Counterpart Check (from pre-limit metadata + code inspection)

| Figma Frame (`02 Light` / `03 Dark`) | Flutter Counterpart | Status |
|---|---|---|
| `Col/01 · Home` (+ Dark) | `/home` (`MainScreen` + `HomeScreen`) | Exists in Light & Dark (parity diffs listed below) |
| `Col/02 · Lounge Details & Rooms` (+ Dark) | `/loungeDetails` (`LoungeDetailsScreen`) | Exists in Light & Dark |
| `Col/03 · Active Session` (+ Dark) | `/activeSession` (`ActiveSessionScreen`) | Exists in Light & Dark |
| `Col/04 · My Bookings` (+ Dark) | `/myBookings` (`MyBookingsScreen`) | Exists in Light & Dark |
| `Col/05 · Profile` (+ Dark) | `MainScreen(initialIndex: 2)` (`ProfileScreen`) | Exists in Light & Dark |
| `Col/06 · Room Card Deep-Dive (All States)` (+ Dark) | **No Flutter screen counterpart** | Component state matrix only (inlines into `RoomsGrid` / `RoomCard`) |
| `Col/07 · Space Archetypes (Light only)` | **No Flutter screen counterpart** | Design-token variant sheet only (resolved in `RoomThemeExtension`) |

- **2 Figma frames (`Col/06` Light, `Col/06` Dark) + 1 Light-only showcase (`Col/07`) = 3 design-spec frames** have no 1:1 Flutter screen route; **29 Flutter routes/modals** (`Splash`, `Onboarding`, `Auth` ×4, `Guards` ×3, `Search`, `Booking`, `Checkout`, `ManualTransferSheet`, `BookingConfirmedDialog`, `AllReviews`, `EditProfile`, `Favorites`, `RedeemPoints`, `PointsHistory`, `MyVouchers`, `Notifications`, `NotificationSettings`, `Terms`, `Support`, `Tournaments` ×4) have **no Figma frame yet**.

---

### Step 1.0 UI Audit Findings (Worst First, 12 Observed Issues)

1. **BookingScreen — Horizontal RenderFlex Overflow (`22px`) in Duration Presets (`15_booking_ar_light/dark`)**
   - **Element:** Duration preset pills row (`1 ساعة` · `2 ساعة` · `3 ساعة` · `وقت مفتوح`) in `lib/features/booking/presentation/widgets/duration_selector.dart:47-82` wrapping `PlaySpotFilterPill` (`lib/art_core/widgets/chips/play_spot_filter_pill.dart:36-65`).
   - **Measured Value:** `RenderFlex overflowed by 22 pixels` on `Row` at `play_spot_filter_pill.dart:48:20` on `390px` viewport (Light & Dark); red/yellow overflow bar cuts across `وقت مفتوح`. Horizontal padding `14.w` × 2 (`28px`) per chip × 4 `Expanded` slots exceeds `390 - 32 (outer) - 28 (card) - 18 (gaps) = 312px`.
   - **User Impact:** Last preset pill `"وقت مفتوح"` is clipped and visibly broken with debug overflow tape; tight taps hit adjacent durations.
   - **Exact Fix:** Wrap `AppText` in `Flexible` with `overflow: TextOverflow.ellipsis` inside `play_spot_filter_pill.dart:59`, or switch `duration_selector.dart:47` to `Wrap(spacing: 8.w, runSpacing: 8.h)` / `SingleChildScrollView(scrollDirection: Axis.horizontal)` with compact `10.w` horizontal padding.

2. **TournamentMatchScreen — Literal `{}` Template Leak in AppBar Title (`33_tournament_match_ar_light/dark`)**
   - **Element:** AppBar title on live match screen (`lib/features/tournaments/presentation/live_match/tournament_match_screen.dart:277` + `assets/lang/ar.json:534`).
   - **Measured Value:** Renders `"الدور الـ {} 1"` at `18.sp` bold in center AppBar because `ar.json:534` defines `"round": "الدور الـ {}"` while line `277` calls `'${AppStrings.round.tr()} ${match.roundNumber}'` instead of `AppStrings.round.tr(args: ['${match.roundNumber}'])`.
   - **User Impact:** Exposes raw format placeholder `{}` at the top of a competitive paid-tournament screen, eroding user trust.
   - **Exact Fix:** Change `tournament_match_screen.dart:277` to `AppStrings.round.tr(args: ['${match.roundNumber}'])`.

3. **HomeScreen — Section Title `"كل الصالات"` Crushed to `0px` by Non-Flexible Sort/Layout Toggles (`10_home_ar_light/dark`)**
   - **Element:** Section header row in `lib/features/home/presentation/widgets/home_lounge_section_header.dart:22-39`.
   - **Measured Value:** At `390px` when `hasLocation == false`, `_SortToggle` renders `"الأقرب (الموقع متوقف)"` + `"الأعلى تقييماً"` alongside `_LayoutModeToggle` (~`358px` total), leaving `<= 0px` for the `Expanded` `AppStrings.allLounges` (`"كل الصالات"`) text on the right — title is completely invisible in both Light and Dark captures.
   - **User Impact:** Section header label disappears and both toggle pills jam flush against the right screen margin.
   - **Exact Fix:** Make `home_lounge_section_header.dart:22` a two-row layout or wrap `_LayoutModeToggle` + `_SortToggle` inside `Flexible`/`SingleChildScrollView(scrollDirection: Axis.horizontal)` with a shorter badge label (`"الأقرب"` + tooltip/muted state instead of parenthetical `"(الموقع متوقف)"`).

4. **Home & Profile — Floating Pill Bottom Navigation Occludes Last Content Row (`10_home_ar_light/dark`, `21_profile_ar_light/dark`)**
   - **Element:** Floating nav capsule inside `Stack` (`lib/features/main/presentation/main_screen.dart:291-325`) sitting over `HomeScreen` lounge card and `ProfileScreen` activity tiles.
   - **Measured Value:** On `10_home_ar_light/dark`, the ~`64px` floating pill + `20.h` bottom margin covers the active first lounge card title (`نوفا إسبورتس لاونج - مدينة نصر`), rating (`4.8 ★`), and discount pill; on `21_profile_ar_light/dark`, it covers the `"مكافآتي"` / `"سجل بطولاتي"` menu rows.
   - **User Impact:** Bottom-most interactive rows require awkward over-scrolling above the floating bar to remain tappable.
   - **Exact Fix:** Reserve explicit bottom inset (`96.h + MediaQuery.paddingOf(context).bottom`) via `SliverPadding` / `SafeBottomSpacer` on `HomeScreen` and `ProfileScreen`, or dock the navigation bar below content inside `Scaffold.bottomNavigationBar`.

5. **TermsAndConditionsScreen — Third Segmented Tab Clipped on `390px` (`29_terms_and_conditions_ar_light/dark`)**
   - **Element:** Fixed 3-tab `TabBar` (`الشروط والأحكام` / `الخصوصية` / `الإلغاء والاسترجاع`) in `lib/features/profile/presentation/legal/terms_and_conditions_screen.dart:145-180`.
   - **Measured Value:** Equal-width tab cells give ~`114px` per tab after `16.w` outer margins; at `12.5.sp * 1.12` (Arabic boost = `14sp`), `"الإلغاء والاسترجاع"` overflows its cell and renders clipped as `"غاء والاسترجاع"`.
   - **User Impact:** First word of the refund policy tab is truncated to gibberish (`"غاء"`).
   - **Exact Fix:** Enable `isScrollable: true` / `tabAlignment: TabAlignment.center` on `TabBar` (`line 152`), or tighten label font to `11.5.sp` (unboosted `maxLines: 1`) / shorten `refundTab` to `"الاسترجاع"`.

6. **ProfileScreen & RedeemPointsScreen — `LoyaltyLevelCard` Hardcodes Dark Gradient Inside Light Mode (`21_profile_ar_light`, `24_redeem_points_ar_light`)**
   - **Element:** Tier balance card (`lib/features/profile/presentation/profile/widgets/loyalty_level_card.dart:51-60, 88, 347-354`).
   - **Measured Value:** Card background hardcodes `Color(0xFF11121F)` -> `Color(0xFF1C1E38)` -> `Color(0xFF0D0E14)` and progress bar hardcodes `#6366F1` -> `#A5B4FC` with `#818CF8` glow regardless of `colors.isDark == false`, contrasting starkly against `#E6E9F2` Light canvas and `#FFFFFF` cards; meanwhile Dark Mode (`21_profile_ar_dark`) keeps `#161822` surface tokens.
   - **User Impact:** Breaks Light Mode surface hierarchy and bypasses light-theme accent tokens (`#4338CA`).
   - **Exact Fix:** Theme `LoyaltyLevelCard` via `PlaySpotColors.of(context)` (dark mode retains deep slate; light mode uses light elevated card or deliberate `#4338CA` branded hero surface) and replace `0xFF6366F1`/`0xFF818CF8` with `colors.accent`/`colors.secondaryAccent`.

7. **SplashScreen & LogoWidget — Bundled `Orbitron` Font Is Completely Unused; `PlaySpot` Wordmark Renders in `Tajawal` (`01_splash_ar_light/dark`)**
   - **Element:** `LogoWidget` wordmark (`lib/art_core/widgets/logo/logo_widget.dart:107-116`) on `SplashScreen` (`lib/features/splash/presentation/splash_screen.dart:180-197`).
   - **Measured Value:** `pubspec.yaml:129-140` bundles `Orbitron` weights 400–800, yet `LogoWidget`'s `Text('PlaySpot', style: TextStyle(...))` specifies **no** `fontFamily: 'Orbitron'`, so in Arabic it inherits `Tajawal` (`fontSize: 34.sp`, `fontWeight: FontWeight.w800`).
   - **User Impact:** Brand wordmark loses its geometric sci-fi/esports typographic identity and fluctuates slightly between Arabic (`Tajawal`) and English (`Roboto`/system default).
   - **Exact Fix:** Explicitly set `fontFamily: 'Orbitron'` on `wordmarkText` in `logo_widget.dart:109` (inside its `LTR` lock) so the English wordmark stays identical in both locales.

8. **Checkout & Search — Bidirectional Number/Minus/Hash Formatting Defects (`11_search_lounges`, `16_checkout`, `18_booking_confirmed_dialog`, `19_active_session`)**
   - **Element:** Discount badges, checkout deduction line, and booking ID labels across RTL screens.
   - **Measured Value:**
     - `11_search_lounges_ar_light`: discount badge renders `"20%-"`.
     - `16_checkout_ar_light`: discount row renders `"48.00- ج.م"`.
     - `18_booking_confirmed_dialog_ar_light`: booking code renders `"bk-1001#"` (hash pushed to right/end).
     - `19_active_session_ar_light`: header pill truncates `#BK-ACT` -> `"BK-ACT#"` AND canteen quick-action button truncates `"طلب مشروبا..."` at `12.5sp` inside a 2-column row (`Row` split 50/50 at `358px`).
   - **User Impact:** Discount amounts appear subtracted awkwardly after digits, booking reference IDs reorder `#`, and primary in-session ordering action is truncated with ellipsis.
   - **Exact Fix:** Wrap formatted currency/code tokens (`#${booking.id.short}`, `-${amount}`) with Unicode isolate `\u2066...\u2069` or `Directionality(textDirection: TextDirection.ltr)` and allow 2 lines or shorter label (`"طلب مقصف"` / `"المشروبات"`) in `active_session_body.dart`.

9. **ForceUpdateScreen — RTL Flips Version Upgrade Direction Badge (`09_force_update_ar_light/dark`)**
   - **Element:** Version diff pill (`v1.0.0` -> `v1.0.0+`) in `lib/features/app_status/presentation/screens/force_update_screen.dart:138-168`.
   - **Measured Value:** Inside RTL without an `LTR` wrapper, `Row` orders current on right and minimum on left with `Icons.arrow_forward_rounded` pointing left, and BiDi flips `'v$minVersion+'` into `"+v1.0.0"` (`v1.0.0 <- +v1.0.0`).
   - **User Impact:** `+` prefix looks like an arithmetic delta and the upgrade flow reads backwards.
   - **Exact Fix:** Wrap lines `138-168` in `Directionality(textDirection: TextDirection.ltr, child: ...)`.

10. **Home & Search — Untranslated Mixed English Strings in Arabic Filters & Venue Cards (`10_home_ar_light/dark`, `11_search_lounges_ar_light/dark`)**
    - **Element:** City filter pills (`Cairo`, `Giza`) in `HomeScreen` and lounge metadata (`1.4 • 4.8 • Cairo كم`) in `SearchScreen`.
    - **Measured Value:** Latin city tokens (`"Cairo"`, `"Giza"`) appear inside Arabic filter bars and mix word order (`"1.4 • 4.8 • Cairo كم"` splits numeric `1.4` away from unit `"كم"` in RTL BiDi).
    - **User Impact:** Disjointed BiDi reading order makes distance vs rating ambiguous at a glance.
    - **Exact Fix:** Resolve localized city names (`city_ar` vs `city`) from DB/translations and isolate `LRE/PDF` around `distance` + `"كم"` separated by `\u200F`.

11. **Profile / RedeemPoints / Vouchers — Copy Tone & Truncation Inconsistency (`21_profile_ar_light`, `17_payment_transfer_sheet_ar_light`, `30_help_support_ar_light`)**
    - **Element:** Referral stats caption (`21_profile` & `24_redeem_points`) + payment/support helper prose.
    - **Measured Value:** Referral caption `"النقاط المكتسبة من الدع..."` (`النقاط المكتسبة من الدعوات`) truncates mid-word inside its `50%` stat cell; meanwhile `VodafoneCashBottomSheet` (`"إرفاق الإيصال مش تأكيد لاستلام الفلوس..."`) and `HelpSupportScreen` (`"احكي لنا المشكلة..."`) mix casual Egyptian colloquial phrasing with formal MSA (`"تنتظر إدارة الصالة الموافقة عليه قبل اعتماده"` in `20_my_bookings`).
    - **User Impact:** Clipped referral KPI label hides metric meaning; tone shifts awkwardly mid-funnel.
    - **Exact Fix:** Shorten referral KPI label in `ar.json` to `"نقاط الدعوات"` and standardize customer-facing Arabic copy register across checkout, bookings, and support.

12. **Dark Mode Target Accent `#6366F1` Contrast Regression on `#FFFFFF` (`play_spot_theme.dart:72`, Measured WCAG Alert)**
    - **Element:** Primary CTA buttons (`onAccent` `#FFFFFF` over `accent`), e.g., Sign In, Checkout Pay CTA (`ادفع الآن`), Join Session (`انضم الآن`), Register (`سجّل الآن`).
    - **Measured Value:**
      - Light target `#4338CA`: `#FFFFFF` on `#4338CA` = **`7.90:1`** (WCAG AAA; up from `6.29:1`), `#4338CA` on `#E6E9F2` canvas = **`6.51:1`** (up from `5.18:1`), `#4338CA` on `#FFFFFF` card = **`7.90:1`**.
      - Dark target `#6366F1`: `#FFFFFF` on `#6366F1` = **`4.47:1`** (**fails WCAG AA `4.5:1` normal text** by `0.03`; current `#6063F0` measured `4.63:1`), `#0D0E14` on `#6366F1` = **`4.31:1`** (also `< 4.5:1`), and `#6366F1` text on `#161822` card = **`3.96:1`** (`< 4.5:1`).
    - **User Impact:** Applying `#6366F1` naively as both dark-mode CTA background (with `#FFFFFF` text) and dark-mode inline text drops button labels below WCAG 2.1 AA `4.5:1`.
    - **Exact Fix:** Keep `accentText` = `#818CF8` (`5.93:1` on `#161822`, `6.46:1` on `#0D0E14`), use `#6366F1` on dark filled surfaces (`>= 14sp` SemiBold/Bold or with `#5B5EE8` / large-text `>= 3:1` threshold verified), and retain `#4338CA` across all Light Mode filled & text tokens.

**Single Highest-Impact Change:** Fix `PlaySpotFilterPill` + `DurationSelector` (`duration_selector.dart:47` & `play_spot_filter_pill.dart:36-65`) and `HomeLoungeSectionHeader` (`home_lounge_section_header.dart:22-39`) so `390px` Arabic layouts never overflow (`22px` RenderFlex crash) or crush section titles to `0px`.

---

## 7.2 Step 1.1 — TOKEN DELTA (Complete File-by-File Inventory)

Case-insensitive scan across `lib/`, `assets/`, and `test/` for `#4F46E5`, `#6366F1`, `#6063F0`, `#4338CA`, `#818CF8`, `#312E81`, `#1E1B4B`, `#A5B4FC`, `#EEF2FF`, `#E0E7FF` found **33 matched lines across 9 files** (`lib/art_core/theme/app_theme.dart` = 0 matches; `lib/art_core/theme/app_colors.dart` = 0 matches, legacy `#00D9FF` / `#A855F7` used only in 6 legacy widget tests under `test/widgets/`).

| File | Line(s) | Current Value & Context | Target Mapping (`#4338CA` Light / `#6366F1` Dark) | Layer |
|---|---:|---|---|---|
| `lib/art_core/theme/play_spot_theme.dart` | 60 | `/// Indigo (#6063F0) anchors filled CTAs` | `#6366F1` (dark comment update) | Inside theme layer |
| `lib/art_core/theme/play_spot_theme.dart` | 61 | `/// while #818CF8 handles icons/links.` | `#818CF8` retained (contrast on `#161822`: `5.93:1` vs `#6366F1` `3.96:1`) | Inside theme layer |
| `lib/art_core/theme/play_spot_theme.dart` | 72 | `accent: Color(0xFF6063F0),` (`PlaySpotColors.dark`) | `Color(0xFF6366F1)` (Dark target) | Inside theme layer |
| `lib/art_core/theme/play_spot_theme.dart` | 74 | `secondaryAccent: Color(0xFF818CF8),` (`PlaySpotColors.dark`) | `#818CF8` retained or mapped per gradient role (near-variant) | Inside theme layer |
| `lib/art_core/theme/play_spot_theme.dart` | 86 | `/// Electric Indigo (#4F46E5).` | `#4338CA` (light comment update) | Inside theme layer |
| `lib/art_core/theme/play_spot_theme.dart` | 97 | `accent: Color(0xFF4F46E5),` (`PlaySpotColors.light`) | `Color(0xFF4338CA)` (Light target) | Inside theme layer |
| `lib/art_core/theme/play_spot_theme.dart` | 98 | `accentSoft: Color(0xFFEEF2FF),` (`PlaySpotColors.light`) | Re-derive soft tint for `#4338CA` (e.g. `#EEF2FF` / `#E0E7FF` check) | Inside theme layer |
| `lib/art_core/theme/play_spot_theme.dart` | 99 | `secondaryAccent: Color(0xFF4338CA),` (`PlaySpotColors.light`) | Already `#4338CA` (shift to `#3730A3` or `#312E81` if gradient contrast needed) | Inside theme layer |
| `lib/art_core/theme/play_spot_theme.dart` | 100 | `secondaryAccentSoft: Color(0xFFE0E7FF),` (`PlaySpotColors.light`) | Soft tint near-variant | Inside theme layer |
| `lib/art_core/theme/play_spot_theme.dart` | 111 | `/// (#818CF8 in dark mode; #6366F1 stays on accent for fills).` | Align doc comment to `#6366F1` / `#4338CA` | Inside theme layer |
| `lib/art_core/theme/play_spot_theme.dart` | 112 | `Color get accentText => isDark ? const Color(0xFF818CF8) : accent;` | Light auto-maps to `#4338CA` (`7.90:1` on white); Dark keeps `#818CF8` (`6.46:1` on `#0D0E14`) | Inside theme layer |
| `lib/art_core/theme/play_spot_theme.dart` | 156 | `const [Color(0xFF6063F0), Color(0xFF4F46E5)]` (`primaryGradient` dark) | Start stop `#6366F1` (end `#4338CA` or `#4F46E5` -> `#4338CA`) | Inside theme layer |
| `lib/art_core/theme/play_spot_theme.dart` | 157 | `const [Color(0xFF4F46E5), Color(0xFF4338CA)]` (`primaryGradient` light) | Start stop `#4338CA`, end `#4338CA` / darker `#3730A3` | Inside theme layer |
| `lib/art_core/theme/play_spot_theme.dart` | 171 | `const [Color(0xFF312E81), Color(0xFF4F46E5), Color(0xFF4338CA)]` (`heroBannerGradient` light) | Replace `#4F46E5` mid-stop with `#4338CA` | Inside theme layer |
| `lib/art_core/theme/play_spot_theme.dart` | 192 | `Color(0xFF6366F1).withValues(alpha: 0.24)` (`accentButtonShadow` dark) | Already `#6366F1` (replace literal with `accent`) | Inside theme layer |
| `lib/art_core/theme/play_spot_theme.dart` | 199 | `Color(0xFF4F46E5).withValues(alpha: 0.18)` (`accentButtonShadow` light) | `#4338CA` (via `accent`) | Inside theme layer |
| `lib/art_core/widgets/cards/lounge_card.dart` | 480 | `const [Color(0xFF312E81), Color(0xFF1E1B4B), Color(0xFF0D0E14)]` (light image placeholder) | Near-variant deep indigo gradient; route through `heroBannerGradient` / theme | **Outside theme layer** |
| `lib/art_core/widgets/logo/logo_widget.dart` | 11–12 | Doc comments citing `#4F46E5` (L11) and `#818CF8` (L12) | `#4338CA` (light, L11) and `#6366F1` (dark, L12) | **Outside theme layer (docs)** |
| `lib/features/home/presentation/widgets/tournament_promo_card.dart` | 189 | `color: const Color(0xFF818CF8)` (clock icon near-variant) | `colors.isDark ? colors.accentText : colors.accent` (`#6366F1` / `#4338CA` or `#818CF8` dark) | **Outside theme layer** |
| `lib/features/lounge_details/presentation/lounge_details/widgets/lounge_hero_header.dart` | 62–63 | `Color(0xFF312E81)` (L62), `Color(0xFF1E1B4B)` (L63) placeholder gradient | Near-variant indigo; use `colors.heroBannerGradient` | **Outside theme layer** |
| `lib/features/lounge_details/presentation/lounge_details/widgets/room_card/room_theme_extension.dart` | 54 | `colors.isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5)` (`pingPong` archetype) | Dark: `Color(0xFF6366F1)` (or `colors.accentText`); Light: `Color(0xFF4338CA)` (`colors.accent`) | **Outside theme layer** |
| `lib/features/lounge_details/presentation/lounge_details/widgets/room_card/room_theme_extension.dart` | 56 | `colors.isDark ? const Color(0xFFA5B4FC) : const Color(0xFF312E81)` (`pc` archetype near-variant) | Theme token or aligned indigo shade | **Outside theme layer** |
| `lib/features/profile/presentation/profile/widgets/loyalty_level_card.dart` | 88 | `const Color(0xFF6366F1).withValues(alpha: 0.14)` (radial orb) | Use `colors.accent` (`#4338CA` light / `#6366F1` dark) | **Outside theme layer** |
| `lib/features/profile/presentation/profile/widgets/loyalty_level_card.dart` | 347–348 | `Color(0xFF6366F1)` (L347), `Color(0xFFA5B4FC)` (L348) progress bar | Light `#4338CA`, Dark `#6366F1` (`colors.accent`) | **Outside theme layer** |
| `lib/features/profile/presentation/profile/widgets/loyalty_level_card.dart` | 354 | `Color(0xFF818CF8)` progress shadow | Use `colors.accent` (`#4338CA` / `#6366F1`) | **Outside theme layer** |
| `lib/features/profile/presentation/profile/widgets/loyalty_level_card.dart` | 392 | `Color(0xFFA5B4FC)` (`platinum` tier metallic tint) | Near-variant metallic indigo | **Outside theme layer** |
| `assets/images/playspot_mark_f2_light.svg` | 4 | `<rect x="40" y="6" width="13" height="13" fill="#4F46E5"/>` | `fill="#4338CA"` | **Outside theme layer (asset)** |
| `assets/images/playspot_mark_f2_dark.svg` | 4 | `<rect x="40" y="6" width="13" height="13" fill="#818CF8"/>` | `fill="#6366F1"` (or keep `#818CF8` if lightened contrast needed on dark mark background) | **Outside theme layer (asset)** |
| `test/art_core/theme/mobile_light_mode_contrast_test.dart` | 70, 72 | `d.accent` `0xFF6063F0` (L70), `d.accentText` `0xFF818CF8` (L72) | Update test expectations to `0xFF6366F1` (L70) and verify AA thresholds | **Outside theme layer (test)** |

**Count:** `33` matched lines across `9` files (`16` lines inside `lib/art_core/theme/play_spot_theme.dart`; `17` lines across `8` files outside the theme layer).

---

## 7.3 Step 2 — Business Map

### 2.1 Actors

`playspot_V2` (`lib/`) is strictly a **Player/Customer** app (0 staff/owner/admin UI screens in `lib/`). Roles normalized in `UserModel.normalizeRole` (`lib/features/auth/data/models/user_model.dart:26-48`): `user`, `cashier`, `staff`, `manager`/`lounge_admin`/`admin`, `owner`/`lounge_owner`, `super_admin`/`superadmin`.

1. **Player (`user`)**: Browses lounges, joins slot waitlist (`join_booking_waitlist`), creates temporary slot holds (`booking_holds`), submits bookings (`create_my_booking_checkout` -> `pending`), uploads transfer receipts (`attach_my_booking_receipt`), cancels `pending`/`upcoming` bookings (`cancel_my_booking`), places pre-booking or in-session canteen orders (`place_canteen_order`), requests session extensions (`request_booking_extension`), enters/submits results/disputes in tournaments, redeems loyalty points (`redeem_points_with_voucher`), submits reviews, edits profile / deletes account (`delete-account` Edge Function). Touches all customer routes in `lib/art_core/router/app_router.dart:303-889`.
2. **Cashier (`cashier`) & Staff (`staff`)**: Provisioned via `supabase/functions/create-lounge-staff/index.ts`; governed by `public.lounge_staff` & `public.lounge_role_permissions` (`supabase/baseline/00000000000000_baseline_schema.sql:1283,1298`). Opens/blind-closes/closes shifts (`20261207120000_shift_close_session_guard_and_overdue_cron.sql:13,136,242`), starts/completes sessions (`complete_booking_session`), approves/extends sessions (`20261207120100:208,369`), logs walk-in canteen orders (`place_canteen_order`), collects cash/deposit/remaining balances into `shift_payments` & `private.booking_money_movements` (`complete_booking_payment`, `verify_booking_deposit_transfer`). Web Dashboard only.
3. **Manager / Owner (`manager` / `lounge_admin` / `owner`)**: Owners provisioned via `supabase/functions/create-lounge-owner/index.ts`. Configures lounge/rooms/open-time/canteen/tournaments, reviews/rejects manual transfers (`reject_manual_booking` `20261027150000:653`), approves/rejects tournament receipts (`tournament_payment_submissions`), initiates/executes `funds_holder = 'lounge'` refunds (`initiate_booking_refund` / `execute_booking_refund` `20261027150000:751,1439`), receives net payouts after `15%` platform commission (`private.platform_commission_rate() = 0.15`, `baseline:26807-26811`). Web Dashboard only.
4. **Super Admin (`super_admin`)**: Governed by `public.platform_super_admins` (`baseline:1478`). Provisions lounge owners, broadcasts announcements (`send-system-announcement`), sets maintenance/force-update config, executes `funds_holder = 'platform'` refunds, settles cash/payout commissions, handles cross-lounge bans/KYC. Web Dashboard only.
5. **System (`pg_cron`, triggers, webhooks, Edge Functions)**:
   - `* * * * *` `playspot-booking-waitlist` (`public.process_booking_waitlist()`, `20260928000013:280-283`)
   - `* * * * *` `playspot-tournament-clock-phases` (`private.advance_tournament_clock_phases()`, `20261015220755:44-45`)
   - `*/2 * * * *` booking reminder & unconfirmed alerts (`20261206120100:26,32-34`)
   - `*/5 * * * *` pending transfer expiry warnings & cancellations (`20261206120200` + `20261206120300:34`)
   - `*/10 * * * *` `check_and_alert_overdue_sessions()` alerts customer at end and lounge at +15m and +60m (`20261207120000:344-536`)
   - Baseline no-show crons (`auto_cancel_no_show_bookings`, `cancel_overdue_cash_bookings`, `handle_no_show_paid_bookings`)
   - Triggers: `handle_new_user`, `award_signup_bonus`, `handle_new_user_notification_settings` (`20261207150000:15,64,107`), FCM push trigger (`send-fcm-notification` `20261207160000`).

### 2.2 Money Flows

| Flow | Exists? | Code / Schema Evidence |
|---|---|---|
| Manual Transfer + Receipt (`vodafone_cash`, `instapay`) | **EXISTS** | `VodafoneCashBottomSheet` (`checkout_payment_methods_section.dart:51-104`); `create_my_booking_checkout` writes `payment_method = 'manual_transfer'`, `payment_status = 'unpaid'`; `attach_my_booking_receipt` (`20261206130000:7-66`); tournament receipts in `tournament_payment_submissions`. |
| Cash at Lounge | **EXISTS** | `checkout_payment_methods_section.dart:106-125`; blocked on first-time booking if `requirePrepaidFirstTime` (`checkout_cubit.dart:182-186`); cashier collects via `complete_booking_payment` (`20261011075336:4`). |
| Customer Wallet Top-Up | **DOES NOT EXIST** | Zero UI/RPCs in `lib/`, `supabase/baseline/`, or `supabase/migrations/`. Exists only in unapplied draft folder `supabase/review/migrations/20260930220000` & `20261001090000` (`lounges.wallet_number` is the lounge's Vodafone Cash number). |
| Wallet Payment (`app_wallet`) | **DOES NOT EXIST** | Enum token in `DbPaymentMethod.appWallet` (`database_types.g.dart:132`) and CHECK constraint only; `complete_booking_payment` (`20261011075336:31-32`) explicitly raises `'USE_VERIFIED_WALLET_PAYMENT'`. |
| Refund to Wallet | **DOES NOT EXIST** | `refund_to_wallet` exists only in unapplied `supabase/review/migrations/20261001090000:415`. |
| Refund to Original Source | **MANUAL OPERATOR ONLY** | Customer `cancel_my_booking` never refunds automatically. Operators execute `initiate_booking_refund` + `execute_booking_refund` (`20261027150000:751,1439`) gated by `funds_holder` (`platform` vs `lounge`); tournaments create `tournament_refunds` (`pending_manual`). |
| Deposit / Partial Payment | **EXISTS** | Activity bookings store `deposit_required` / `deposit_amount` (`20261206130200:365-372`); settled via `verify_booking_deposit_transfer` & `mixed` collection (`20261025225255:356,398-403`). |
| Extras / Canteen (Pre-book & In-session) | **EXISTS** | `BookingCanteenOfferDialog` & `ActiveSessionRemoteDataSource.placeOrder` -> `place_canteen_order` (`20261207120300:133`). |
| Automatic Overtime Fee | **DOES NOT EXIST** | Only countdown badge `"Overtime"` (`active_session_banner.dart:245`) and `*/10` overdue alerts; charge increases only on manual extension (`extend_booking_session`) or cashier closing an open-time session (`complete_booking_session`). |
| Voucher Discount | **EXISTS** | `validate_voucher_by_code` + `consume_voucher_by_code` (`20261206130200:318-354`). |
| Loyalty Redemption | **EXISTS** | `redeem_points_with_voucher` (`RedeemPointsScreen` -> `MyVouchersScreen` / `PointsHistoryScreen`). |
| Cancellation Fee | **DOES NOT EXIST** | `cancel_my_booking` charges 0 fee; `get_branch_booking_refund_policy` is only read during manual operator refund initiation (`20261027150000:901`). |
| No-Show Fee | **DOES NOT EXIST** | Overdue no-show crons transition status to `cancelled` with zero fee deduction. |

### 2.3 Booking Lifecycle

1. **Slot Hold (`booking_holds`, `baseline:947`)**: `3–30m` clamped TTL (`20261206130100:218`); released on checkout submit or exit (`checkout_cubit.dart:105-114`).
2. **Created (`pending`)**: `create_my_booking_checkout` inserts `status = 'pending'`, `payment_status = 'unpaid'`. Manual transfers get `pending_transfer_expires_at` (`20261206120200:46-53`) monitored by `*/5` expiry cron.
3. **Confirmed (`upcoming`)**: Operator approves cash/transfer receipt -> `upcoming` (`confirm_future_booking_request`); `*/2` reminder cron fires pre-session alerts.
4. **In Progress (`in_progress`)**: Staff checks user in -> `ActiveSessionCubit` tracks remaining/overtime against server clock offset (`active_session_model.dart:190-199`); supports canteen orders (`place_canteen_order`) and extension requests (`request_booking_extension`).
5. **Completed (`completed`)**: Staff closes session (`complete_booking_session`) & settles balance (`complete_booking_payment`).
6. **Cancelled / Rejected / Expired (`cancelled`, `rejected`, `expired` in DB)**: Customer cancel (`cancel_my_booking`) -> `cancelled`; operator transfer reject (`reject_manual_booking`) -> `rejected`; no-show crons -> `cancelled`; DB enum includes `'expired'` (`baseline:79`) which is **omitted** from Dart `BookingStatus` (`lib/core/constants/booking_status.dart:1-54`). Overlap exclusion constraint `bookings_room_booking_period_excl` (`baseline:27652`) only excludes `('cancelled', 'rejected')`.

### 2.4 Features, Options & Unexposed Code

- **Active options:** `RoomArchetype` (`vip`, `billiards`, `pingPong`, `pc`, `standard`); `SpaceTypeSelector` (`all`, `vip_room`, `standard_room`, `private`, `open_area`, `simulator`, `vr`); `room_activities`; `PlayMode` (`single`, `multi`) + `extraControllersCount`; duration presets `[60, 120, 180]` + custom `15m..maxDuration`; canteen extras + combos; `vodafoneCash`/`instaPay`/`cash`; vouchers; loyalty tiers (`Bronze`/`Silver`/`Gold`/`Platinum`) & missions; FCM + Realtime notifications; Email/Password, Email OTP, Google & Facebook OAuth, Phone completion gate (`/complete-profile`), Delete Account; Single-elimination / tournament bracket feed, match check-in, result + screenshot upload, dispute.
- **Built / Defined in Code with NO Exposed UI (8 items):**
  1. `FawryCodeBottomSheet` (`lib/features/checkout/presentation/widgets/fawry_code_bottom_sheet.dart:18`) & `fawry`/`card` strings — dead/unwired.
  2. `app_wallet` (`DbPaymentMethod.appWallet`) — rejected at DB payment RPC, no UI screen.
  3. Saved Payment Methods setting (`notification_settings_screen.dart:73-75`) — shows `"Coming Soon"` toast only.
  4. `BookingQrDialog` (`lib/features/my_bookings/presentation/widgets/booking_qr_dialog.dart:17`) — unused anywhere in `lib/`.
  5. `QrLocationDialog` (`lib/features/notifications/presentation/widgets/qr_location_dialog.dart:14`) — unused anywhere in `lib/`.
  6. `KycModel` (`lib/features/profile/data/models/kyc_model.dart:5`) & `NotificationType.kyc` — no KYC screen.
  7. `get_branch_booking_refund_policy` & `private.booking_refund_requests` — 0 occurrences in `lib/`; no customer refund status/policy screen.
  8. True open-time booking (`is_open_time = true`) & `expired` booking status badge/filter.

### 2.5 Contradictions (10 Verified)

1. **Late arrival policies contradict 3 ways:** `en.json:251` says cash bookings cancel if not arriving `10 min` *before* start (`lounge.cashGracePeriodMinutes` = `10`), while `cancel_overdue_cash_bookings()` cancels *after* `start + 10m`; `booking_card_notice_callout.dart:77` displays hardcoded `20 min` (`auto_cancel_no_show_bookings()`); `en.json:250` promises prepaid time simply runs from start with no cancel, yet `handle_no_show_paid_bookings()` (`baseline:16400`) auto-cancels **paid** bookings at `+15m` with no auto-refund.
2. **Broken Quick Rebook route:** `quick_rebook_bottom_sheet.dart:89-99` calls `pushNamed(RouterKeys.bookingDetails, extra: BookingDetailsParams)` without `pathParameters['id']` — hitting `MyBookingsScreen` (`/booking-details/:id`) instead of `/booking`.
3. **`in_progress` misclassified & mislabeled in `MyBookings`:** `my_bookings_cubit.dart:69` puts `BookingStatus.inProgress` into `pastBookings`, and `booking_card.dart:359` falls into `_ => 'Completed'`!
4. **Missing `expired` in Dart & DB exclusion:** `BookingStatus.fromString('expired')` (`booking_status.dart`) silently maps `'expired'` to `pending`; `bookings_room_booking_period_excl` (`baseline:27652`) only excludes `('cancelled','rejected')`, not `'expired'`.
5. **"Open" duration pill is fixed-time:** `duration_selector.dart:34-35,72-77` labels `maxDuration` (`> 180`m) as `"وقت مفتوح"`, yet `create_my_booking_checkout` creates a fixed booking, never `is_open_time = true`.
6. **`open_time_minimum_minutes` mismatch:** `lounges` defaults to `60` (`baseline:797`), while `rooms` (`baseline:348`), room RPCs (`baseline:5085`), and `complete_booking_session` (`baseline:7363`) default to `30`.
7. **Room archetype vs filter taxonomy drift:** `RoomArchetype` (`{vip, billiards, pingPong, pc, standard}`) != `SpaceTypeSelector` (`{all, vip_room, standard_room, private, open_area, simulator, vr}`).
8. **Client-server RPC contract drift:** `BookingRemoteDataSource.extendSession` (`line 389-415`) sends ignored `p_additional_cost` + throws hardcoded Arabic error text; `placeCanteenOrder` (`line 457-494`) sends 7 unused payload fields ignored by `place_canteen_order`.
9. **Auth guard precedence & force-update omission:** `AppRouter.evaluateRedirect` (`app_router.dart:232-244`) checks `isPhoneMissing -> /complete-profile` *before* `user.isBanned -> /banned-account`; `forceUpdate` isn't checked in `evaluateRedirect`.
10. **Hardcoded operational numbers & theme token drift:** Hardcoded fallback `'01012345678'` (`VodafoneCashBottomSheet`), `'201000000000'` (`MaintenanceScreen`), `id123456789` (`ForceUpdateScreen`), `#6366F1` in `play_spot_theme.dart:111,192` vs `#6063F0` at `line 72`, plus 8 files hardcoding accent/indigo outside `lib/art_core/theme/`.

**Count:** `5` actors, `13` audited money flows (`7` active, `5` non-existent in active schema/app, `1` operator-only manual), `6` booking lifecycle stages, `8` unexposed code features, `10` verified contradictions.

---

## 7.4 Step 3 — Screen Inventory (All Core, Feature & Business-Derived Screens)

| Screen | Exists in Flutter? | Figma Frame? | Purpose / Primary CTA | Source (`file`) |
|---|---|---|---|---|
| **Core — Home** | Yes (`/home`) | Yes (`Col/01` L & D) | Lounge discovery, active session banner, promos, categories, filters; **Broken in 390px AR (`0px` title + nav overlap)** | `lib/features/home/presentation/home_screen.dart` |
| **Core — Lounge Details & Rooms** | Yes (`/loungeDetails`, `/roomDetails/:roomId`) | Yes (`Col/02` L & D) | Hero gallery, map/payment accordion, amenities, room cards, date strip; **sticky CTA** | `lib/features/lounge_details/presentation/lounge_details/lounge_details_screen.dart` |
| **Core — Active Session** | Yes (`/activeSession`) | Yes (`Col/03` L & D) | Live countdown/overtime ring, extend time, order canteen, request staff, live bill | `lib/features/active_session/presentation/active_session_screen.dart` |
| **Core — My Bookings** | Yes (`/myBookings`, `/booking-details/:id`) | Yes (`Col/04` L & D) | Upcoming / Past / Cancelled bookings, receipt upload, cancel, rebook, QR | `lib/features/my_bookings/presentation/my_bookings_screen.dart` |
| **Core — Profile** | Yes (`MainScreen` tab 2) | Yes (`Col/05` L & D) | Loyalty tier card, referral code/share, points/vouchers/tournaments links, logout | `lib/features/profile/presentation/profile/profile_screen.dart` |
| **Spec — Room Card Deep-Dive** | **No** (Spec only) | Yes (`Col/06` L & D) | Figma showcase of all room card states (`available`, `occupied`, `peak`, `selected`, etc.) | `lib/features/lounge_details/.../room_card/` |
| **Spec — Space Archetypes** | **No** (Spec only) | Light only (`Col/07`) | Figma showcase of 5 room archetypes (no Dark frame in Figma) | `lib/features/lounge_details/.../room_theme_extension.dart` |
| **1. Splash** | Yes (`/`) | **No** | Branding init & app-status/session routing (**missing `Orbitron` wordmark font**) | `lib/features/splash/presentation/splash_screen.dart` |
| **2. Onboarding** | Yes (`/onboarding`) | **No** | 3-slide carousel + AR/EN switcher + Skip/Start | `lib/features/onboarding/presentation/onboarding_screen.dart` |
| **3. Auth (Sign In / Sign Up / Reset / OTP)** | Yes (`/signIn`, `/signUp`, `/verifySignupOTP`) | **No** | Email/social auth, forgot password modal/OTP, resend cooldown | `lib/features/auth/presentation/` |
| **4. Complete Profile Gate** | Yes (`/complete-profile`) | **No** | Collects missing phone + optional avatar after social sign-in | `lib/features/auth/presentation/sign_up/complete_profile_screen.dart` |
| **5. System Guards (Maintenance / Force Update / Banned)** | Yes (3 routes) | **No** | Blocks usage with support contact / store update / logout (**LTR version bug**) | `lib/features/app_status/presentation/screens/`, `banned_account_screen.dart` |
| **6. Search Lounges** | Yes (`/searchScreen`) | **No** | Debounced search, open-now / rating / nearest filter pills, results list | `lib/features/search/presentation/search_screen.dart` |
| **7. All Reviews** | Yes (`/allReviews`) | **No** | Rating summary card + scrollable user reviews list | `lib/features/lounge_details/presentation/reviews/all_reviews_screen.dart` |
| **8. Room Booking (Date/Time/Duration/Waitlist)** | Yes (`/booking`) | **No** | Duration selector (**22px overflow**), 15m slot grid, peak markers, extra controllers, waitlist | `lib/features/booking/presentation/booking_screen.dart` |
| **9. Checkout** | Yes (`/checkout`) | **No** | Hold countdown (`10:00`), session cost breakdown, promo voucher apply, payment method | `lib/features/checkout/presentation/checkout_screen.dart` |
| **10. Manual Transfer Payment Sheet** | Yes (bottom sheet) | **No** | Wallet/InstaPay number copy, sender ref, receipt image camera/gallery, WhatsApp fallback | `lib/features/checkout/presentation/widgets/vodafone_cash_bottom_sheet.dart` |
| **11. Booking Confirmation (QR Dialog)** | Yes (dialog) | **No** | QR code + short booking code (**`#` RTL flip**) + CTA to My Bookings | `lib/features/checkout/presentation/widgets/booking_confirmed_dialog.dart` |
| **12. Favorites** | Yes (`/favorites`) | **No** | Saved lounges list with toggle heart | `lib/features/favorites/presentation/favorites_screen.dart` |
| **13. Edit Profile** | Yes (`/editProfile`) | **No** | Avatar picker, name/phone/email/GPS city, save, destructive delete account | `lib/features/profile/presentation/edit_profile/edit_profile_screen.dart` |
| **14. Loyalty & Redeem Points** | Yes (`/redeemPoints`) | **No** | Balance card, invite-friends stats (**clipped KPI**), missions, voucher reward catalog | `lib/features/profile/presentation/profile/redeem_points_screen.dart` |
| **15. Points History** | Yes (`/pointsHistory`) | **No** | Points balance hero + paginated earned/spent transactions | `lib/features/profile/presentation/profile/points_history_screen.dart` |
| **16. My Vouchers** | Yes (`/myVouchers`) | **No** | Available / Used / Expired tabs + copy code ticket cards | `lib/features/profile/presentation/profile/my_vouchers_screen.dart` |
| **17. Notifications** | Yes (`/notifications`) | **No** | Grouped feed (Today / Earlier), unread highlight, mark-all-read, deep-link tap | `lib/features/notifications/presentation/notifications_screen.dart` |
| **18. Settings (Theme / Lang / Notification Prefs)** | Yes (`/notification-settings`) | **No** | Theme selector (System/Light/Dark), AR/EN switch, **dead Saved Payments link**, push toggles | `lib/features/profile/presentation/settings/notification_settings_screen.dart` |
| **19. Help & Support** | Yes (`/help-support`) | **No** | Category ticket form, WhatsApp/phone/email launch, FAQ accordion | `lib/features/profile/presentation/support/help_support_screen.dart` |
| **20. Terms / Privacy / Refund Legal** | Yes (`/terms-and-conditions`) | **No** | 3-tab policy reader (**tab 3 clipped `"غاء والاسترجاع"`**) | `lib/features/profile/presentation/legal/terms_and_conditions_screen.dart` |
| **21. Tournaments Feed** | Yes (`/tournaments`) | **No** | Search + registration/check-in filters + tournament prize/slots cards | `lib/features/tournaments/presentation/tournaments_feed/tournaments_feed_screen.dart` |
| **22. Tournament Details (Bracket / Prizes)** | Yes (`/tournaments/:id`) | **No** | Hero meta, Overview / Bracket / Prizes tabs, register/payment/check-in bar | `lib/features/tournaments/presentation/tournament_details/tournament_details_screen.dart` |
| **23. Tournament Live Match** | Yes (`/tournaments/:id/match/:matchId`) | **No** | Scoreboard (**broken `الدور الـ {} 1`**), Win/Loss proof upload, confirm/dispute | `lib/features/tournaments/presentation/live_match/tournament_match_screen.dart` |
| **24. Tournament History** | Yes (`/tournaments-history`) | **No** | Summary counters (total/confirmed/completed) + participation cards | `lib/features/tournaments/presentation/history/tournament_history_screen.dart` |
| **25. Room Details Deep-Link** | **Partial** (`/roomDetails/:roomId`) | **No** | Loads room->lounge and swaps into `LoungeDetailsScreen`; no standalone room showcase | `lib/features/lounge_details/presentation/lounge_details/room_details_screen.dart` |
| **26. Booking Details Deep-Link (`/booking-details/:id`)** | **Partial** (`/booking-details/:id`) | **No** | Opens `MyBookingsScreen` with highlight scroll rather than dedicated detail/receipt screen | `lib/art_core/router/app_router.dart:821-840` |
| **27. Saved Payment Methods / Wallet** | **Missing** (Toast stub only) | **No** | Referenced in `NotificationSettingsScreen` -> shows `"Coming soon"`; no customer wallet in active DB | `notification_settings_screen.dart:548-551` |
| **28. Booking Refund Policy & Refund Tracker** | **Missing** | **No** | Backend RPC `get_branch_booking_refund_policy` & `private.booking_refund_requests` unexposed on mobile | `supabase/migrations/20261025225913` |
| **29. KYC Verification Screen** | **Missing** | **No** | Dead `KycModel` & `NotificationType.kyc` with zero submission UI | `lib/features/profile/data/models/kyc_model.dart` |
| **30. Fawry / Card Payment Checkout** | **Missing** (Dead sheet) | **No** | `FawryCodeBottomSheet` + strings exist but unhooked in `CheckoutScreen` | `fawry_code_bottom_sheet.dart:18` |

**Count Line:** `29` exist (`5` with Figma Light+Dark counterparts + `24` Flutter-only screens/modals), `3` partial (`RoomDetails`, `BookingDetails`, plus 3 Figma-only design frames `Col/06 L`, `Col/06 D`, `Col/07 L`), `4` missing business/model-implied screens (`Saved Payment Methods / Wallet`, `Refund Policy & Tracker`, `KYC`, `Fawry / Card`).

---

## 7.5 Step 4 — Case & State Matrix

| Screen / Component | Designed / Existing States | Missing States (No UI / Broken) | Needs Dedicated Figma Frame? |
|---|---|---|---|
| **Home (`/home`)** | Loading (`AppLoader`), Success (with active session banner, promos, categories, grid/list), Filter by city/category, Pull-to-refresh (`AppRefreshIndicator`), Global offline banner | **AR 390px title crushed (`0px`) when location off**, Floating-nav card occlusion, **No true empty-state when filter matches 0 lounges cleanly without broken header**, Location-denied inline CTA | Yes (update `Col/01` Light & Dark + responsive AR states) |
| **Search (`/searchScreen`)** | Initial/Suggested, Debounced Search Loading, Results List (`1.4 • Cairo`), Error + Retry (`AppStateView.error`) | Empty no-results illustration refinement, Mixed EN/AR distance BiDi separation | **Yes (`Auth/Utility` flow — no Figma frame exists)** |
| **Lounge Details (`/loungeDetails`)** | Loading (`RoomsGrid` shimmer/loader), Loaded rooms + amenities + date chips, Closed lounge notice, Room selected -> Sticky CTA, Pull-to-refresh, Reviews/Rooms error (`SliverAppStateView`) | All rooms occupied on date empty CTA, Deep-link invalid ID fallback UI | Yes (update `Col/02` L & D) |
| **Booking (`/booking`)** | Preset durations (`1h/2h/3h` + max-duration pill), Custom `+/- 30m` stepper, Period filter (`All/Morning/Afternoon/Evening`), Available vs Peak vs Disabled past slots, Extra controllers, Slot error toast, Join Waitlist | **22px RenderFlex overflow in Arabic `390px`**, Day closed empty state, Full-day waitlist hero CTA, Honest fixed-max vs true `is_open_time` distinction | **Yes — critical flow missing from Figma** |
| **Checkout (`/checkout`)** | Hold countdown (`remainingSeconds`), Valid promo voucher applied, Payment selector (`vodafoneCash`/`instaPay`/`cash`), First-time cash disabled guard, Submit loading, **Hold expired (`isHoldExpired`) alert**, Error toast | Server quote recalculation mismatch banner, Offline disabled pay CTA, Dead `FawryCodeBottomSheet` / Wallet removed cleanly | **Yes — critical money flow missing from Figma** |
| **Manual Transfer Sheet (`VodafoneCashBottomSheet`)** | Hold countdown badge, Switch `Vodafone Cash` / `InstaPay`, Copy wallet number, Camera/Gallery receipt picker, Submitting loading, WhatsApp fallback | Inline field validation clarity (sender ref `< 6 chars`), Offline upload queued/failed recovery sheet, Proof size/type rejection state | **Yes — core payment step missing from Figma** |
| **Booking Confirmed Dialog** | QR display, Booking ref, Navigate to My Bookings | Share QR / Add to Calendar action, `#` RTL isolation, Cash-at-lounge variant (pending arrival) | Modal variant of Checkout frame |
| **Active Session (`/activeSession`)** | Loading, Active countdown + progress ring, Overtime state, Extend time modal + quotes, Extension pending/approved/rejected toast, Order canteen sheet, Request staff help, Bill breakdown | **Canteen button ellipsis truncation (`طلب مشروبا...`)**, Inline extension pending status card (currently toast only), Session ended/receipt summary transition, Offline banner lock on paid orders | Yes (update `Col/03` L & D) |
| **My Bookings (`/myBookings`)** | Loading (`AppLoader`), Error + Retry (`AppStateView.error`), Empty per tab + Pull-to-refresh, Upcoming (`pending` / `upcoming` cards + notice callout), Past, Cancelled, Upload/Re-upload transfer receipt (`rejected`), Cancel reason dialog, Leave Review dialog | **`in_progress` active session misclassified in Past & labeled "Completed"**, Missing `expired` status badge (`BookingStatus` gap), Quick Rebook destination broken (`/booking-details/:id` instead of `/booking`), Cancelled/Refund manual status badge (`pending_manual`/`refunded`) | Yes (update `Col/04` L & D for all 7 DB statuses) |
| **Profile & Loyalty (`MainScreen` tab 2 / `/redeemPoints` / `/myVouchers` / `/pointsHistory`)** | Loaded tier card (`Bronze..Platinum`), Referral card, Missions empty, Redeem confirm, Vouchers tabs (`Available`/`Used`/`Expired`), Points history pagination | **Light-mode themed `LoyaltyLevelCard` (currently hardcoded dark `#11121F`)**, Profile-level Error/Retry view, Offline cached-state timestamp banner | Yes (update `Col/05` L & D + Loyalty sub-frames) |
| **Notifications & Settings (`/notifications` & `/notification-settings`)** | Grouped notifications (`Today`/`Earlier`), Mark all read, OS permission prompt banner, Theme (`System`/`Light`/`Dark`), Locale (`ar`/`en`), Push category switches | Notifications Error + Retry (`noRetry` if silent!), **Dead Saved Payment Methods item (`Coming soon` toast)** | **Yes — Settings frame missing from Figma** |
| **Auth (`/signIn`, `/signUp`, `/verifySignupOTP`, `/complete-profile`)** | Form validation, Show/hide password, Social buttons (`Google`/`Facebook`), Avatar upload, 6-digit OTP + resend timer | Email-unverified prompt recovery, Ban-before-Phone guard order fix, Loading overlay vs button spinner consistency | **Yes — 4 Auth frames missing from Figma** |
| **System Guards (`/banned-account`, `/maintenance`, `/force-update`)** | Ban reason + support + sign out; Maintenance message + WhatsApp; Force update version diff + store CTA | **Force-update LTR arrow/version fix**, Support phone load failure fallback (`010123...`) | **Yes — 1 Guard template frame missing from Figma** |
| **Tournaments (`/tournaments`, `/:id`, `/:id/match/:matchId`, `/tournaments-history`)** | Feed filters, Registration Open/Waitlist/Check-In Open states, Single-elim Bracket tree, Prizes list, Live Match check-in/submit score+proof/confirm/dispute, History counters | **Live match `الدور الـ {} 1` literal placeholder bug**, Walkover/Bye & No-Show match states, Rejected tournament payment re-upload UI, Offline read-only bracket guard | **Yes — 4 Tournament frames missing from Figma** |

**Count Line:** `52` states exist/implemented across screens (plus `13` Figma frames total), `31` states missing or defective in UI/code, `14` distinct screen/flow groups lack a Figma frame (`+5` existing Figma frames need updates), requiring **`19` new/updated Figma screen sets (38 Light+Dark frames)** if full app coverage is brought into Figma (minimum **`14` Light frames** for missing core journeys: Auth×4, Search, Booking, Checkout, Transfer Sheet, Settings, Support/Legal, Tournaments×4).

---

## 7.6 Step 5.1 — Palette & Typography Mismatch Table

| Dimension | PlaySpot Flutter Repo (`dev` + Step 1.1 Targets) | Figma Reference File (Prompt Spec) | Recommendation |
|---|---|---|---|
| **Canvas (Light)** | `#E6E9F2` (`PlaySpotColors.light.canvas`, `play_spot_theme.dart:89`) | `#F8F9FB` | Choose **one** deliberately: `#E6E9F2` gives crisp white `#FFFFFF` card separation without shadows (`card contrast`), while `#F8F9FB` is softer/airier near-white requiring borders (`#E2E8F0`) to separate cards. **Winner if aligning to shipped mobile app: Repo `#E6E9F2`** (or update `play_spot_theme.dart:89` to `#F8F9FB` if soft off-white Figma frames win — **requires explicit owner sign-off**). |
| **Brand Accent** | Pre-delta: `#4F46E5` Light / `#6063F0` Dark<br>Post-Step 1.1: **`#4338CA` Light / `#6366F1` Dark** (`play_spot_theme.dart:72,97`) | `#2563EB` (Cobalt Blue) | **Winner: Repo Indigo (`#4338CA` Light / `#6366F1` Dark)** with `#818CF8` for dark-surface text (`5.93:1`) and `#4338CA` AA/AAA (`7.90:1` on white, `6.51:1` on `#E6E9F2`, vs `#2563EB` `4.91:1` on `#F8F9FB`). Keep Dark CTA button legibility checked (`#FFFFFF` on `#6366F1` = `4.47:1`). |
| **Arabic Font** | `Tajawal` bundled (`pubspec.yaml:141-156`) + `1.12x` height boost in `FontsManager` (`font_manager.dart:26-29`) | `Plus Jakarta Sans` (Latin-only sans) | **Winner: Repo `Tajawal` for Arabic** (`Plus Jakarta Sans` lacks Arabic glyphs and falls back unpredictably to system Noto/Tahoma). Use `Plus Jakarta Sans` (or bundled Latin) **only** for Latin/EN while forcing `Tajawal` when `ar`. |
| **Splash Font** | `Orbitron` bundled (`pubspec.yaml:129-140`), **currently unwired** in `LogoWidget` (`logo_widget.dart:107-116`, renders `Tajawal` in `ar`) | `Plus Jakarta Sans` / no separate Orbitron splash | **Winner: Repo intentional spec — wire `Orbitron` on `LogoWidget` Latin wordmark (`"PlaySpot"`)** inside its `Directionality.ltr` box (`logo_widget.dart:131`), while keeping Arabic tagline below in `Tajawal`. |

**Overall Side Winner:** **Flutter Repo wins on Functional & Arabic Brand System** (`Tajawal`, `Orbitron` wordmark, higher-contrast `#4338CA` light accent + `#E6E9F2` card-separating canvas); **Figma wins on Visual Polish & Extended State Completeness** (once tokens in Figma are swapped from `#2563EB` / `#F8F9FB` -> `#4338CA` / `#E6E9F2` and missing Flutter screens are added).

---

## 7.7 OPEN QUESTIONS (Resolved Decisions for Non-Figma Build)

1. Should `#4338CA` / `#6366F1` replace every `#4F46E5` / `#6063F0` reference or preserve `#818CF8` for dark-mode text? **Choice:** Map Light accent/fills/text to `#4338CA` and Dark fills/focus to `#6366F1`, while **preserving `#818CF8` as `accentText` in Dark Mode** because `#6366F1` on `#161822` card drops to `3.96:1` (`< 4.5:1` WCAG AA) whereas `#818CF8` scores `5.93:1`.
2. Should `#FFFFFF` text stay on `#6366F1` Dark CTA buttons despite `4.47:1` contrast? **Choice:** Either darken `#6366F1` slightly for filled dark buttons to `#585BE6` (`>= 4.9:1`) or enforce `>= 14.sp` Bold (`>= 3:1` WCAG large/bold interactive minimum) across all `AppButton` primary CTAs.
3. Which source of truth governs late-arrival grace minutes (`10m` cash DB vs `15m` paid DB cron vs `20m` UI callout)? **Choice:** Align UI callouts (`booking_card_notice_callout.dart`, `ar.json`/`en.json`) to dynamically read `lounge.cashGracePeriodMinutes` (`10m`) instead of hardcoded `20m`, and stop cancelling *prepaid* bookings at `+15m` without refund unless policy explicitly states so.
4. Should `"وقت مفتوح"` remain on customer `DurationSelector`? **Choice:** Rename `"وقت مفتوح"` in `DurationSelector` to `"الحد الأقصى المتاح"` (or pass `is_open_time = true` explicitly via backend) so customers aren't misled into fixed multi-hour charges.
5. How should Quick Rebook (`/booking-details/:id` bug) be fixed? **Choice:** Route `quick_rebook_bottom_sheet.dart:96` to `RouterKeys.booking` with `BookingDetailsParams`.

---

## 7.8 What Could Not Be Determined Without Figma

1. **Exact visual typography ramp, spacing grid, and elevation/border tokens** inside Figma `01 Foundations & Tokens` (only summary notes that spacing/radius tokens are absent in Figma; exact px values per frame cannot be measured without `get_design_context`).
2. **Exact layout structure, component hierarchy, and Arabic RTL mirroring status** of the `13` existing Figma frames (`Col/01..07` Light, `Col/01..06` Dark) — e.g., whether Figma frames use `#2563EB` everywhere or already include room-state badges/filters matching `RoomsGrid`.
3. **Exact visual content of `Col/06 · Room Card Deep-Dive (All States)` and `Col/07 · Space Archetypes (Light)`**, so it cannot be verified which of Figma's card states already cover or conflict with Dart `RoomArchetype` vs `SpaceTypeSelector`.
4. **Whether any Figma frame includes screens/cards not reflected in its frame name** (such as bottom sheets, modal overlays, or tournament previews nested inside another frame).
5. **Exact visual diff between the 5 Flutter core screens (`Home`, `Lounge Details`, `Active Session`, `My Bookings`, `Profile`) and their corresponding Figma frames**, since live `get_screenshot` comparisons are rate-limited on Starter plan.
