# Wishlist & follow-notifications — system study

Branch: `feat/wishlist-follow-notifications`, cut from `origin/dev` @ `b5c101ec`.
Phase 1 only. **No database was contacted.** Every statement below comes from reading
files in this repository. Where the repository cannot answer a question, I say so
instead of guessing.

Line references are to the commit this branch was cut from; they will drift.

---

## 1. Notifications: how they work today

**Short version: a real notification system already exists.** In-app rows, a push
transport, a device registry, per-user settings, realtime delivery, dedupe guards and
bilingual enforcement are all present and in use. This feature must extend it, not
build a second one.

### 1.1 The pipeline

```
domain event (booking, canteen, tournament, offer, …)
   ↓  AFTER INSERT/UPDATE trigger on the domain table
INSERT INTO public.notifications        ← the single carrier for every notification
   ↓  BEFORE INSERT guards
   │    enforce_bilingual_notification()        ar+en title and body required
   │    guard_duplicate_booking_notification()  5-minute dedupe, advisory lock
   │    guard_duplicate_event_notification()    same, non-booking types
   ↓  AFTER INSERT trigger
   │    handle_notification_webhook()  → pg_net POST → edge function
   ↓
edge function send-fcm-notification → FCM → device
   ↓
supabase_realtime publication → Flutter subscribes → in-app list + toast
```

Evidence:

| What | Where |
| --- | --- |
| `public.notifications` table | `supabase/baseline/00000000000000_baseline_schema.sql:1368` |
| `public.notification_settings` table | `supabase/baseline/00000000000000_baseline_schema.sql:1352` |
| `public.user_devices` (FCM tokens, multi-device) | `supabase/migrations/20261207160000_notifications_schema_devices_webhook_realtime.sql:240` |
| Allowed `type` list, 52 values | same file, `is_allowed_notification_type()` at line 16 |
| Bilingual enforcement | `baseline…schema.sql:9796` (`enforce_bilingual_notification`) |
| Webhook → edge function | same file, `handle_notification_webhook()` at line 97 |
| Realtime publication for `notifications` | same file, lines 392–407 |
| Booking lifecycle producer | `supabase/migrations/20261207160100_notifications_producers_dedupe_and_policies.sql:267` (`handle_booking_notifications`) |
| Dedupe guards | same file, lines 422 and 508 |
| Unread count RPC | `20261207160000_…:211` (`get_unread_notification_count`) |
| Paged read RPC | `baseline…schema.sql:14420` (`get_notifications_page`) |
| Push gating by settings | `supabase/functions/send-fcm-notification/index.ts:125` (`shouldDeliverPush`) |
| Existing cron jobs | `20261206120100_booking_reminder_and_alert_cron.sql`, `20261206120300_h2_pending_transfer_expiry_scheduler.sql` |

### 1.2 What the user's settings look like today

`public.notification_settings` is **one row per user, global**:

`push_enabled`, `booking_updates`, `offers_enabled`, `events_enabled`,
`system_notifications`, `staff_alerts`.

Created automatically by `handle_new_user_notification_settings()` on profile insert
(`baseline…schema.sql:16342`). RLS: user can select/insert/update their own row only
(`baseline…schema.sql:32828–32884`).

**There is no per-lounge setting anywhere in the system.** That is the gap this
feature fills.

### 1.3 What happens when notifications are off

Two different things, and the difference matters:

- **Push** is genuinely gated. `shouldDeliverPush()` in the edge function checks
  `push_enabled` first, then the per-type flag, and skips the FCM send. The row is
  still written and `push_status` is recorded as `skipped`.
- **The in-app row is not gated at all.** `get_notifications_page` reads
  `public.notifications` with no join to `notification_settings`. Turning off
  "offers" stops the push but the offer still appears in the notification centre.

So today a "switch off" is a push-only switch. I am **not** changing that behaviour
for existing types — changing it would silently empty people's notification centres.
For the five new wishlist types I gate at the producer instead, so a muted type never
creates a row at all (see §2.5).

### 1.4 What is missing for this feature

1. No per-lounge (or per-follow) notification preference of any kind.
2. No frequency cap of any kind. Only a 5-minute duplicate guard per entity.
3. No priority arbitration — every producer inserts independently.
4. No attribution. Nothing records whether a booking followed a notification.
5. No producer for availability, offers, tournaments or room turnover. Only booking
   lifecycle, canteen, KYC, loyalty, payout and staff events have producers.

---

## 2. The data model

Read from `supabase/baseline/00000000000000_baseline_schema.sql`, which is a real
schema dump of the target database, not a hand-written ideal.

### 2.1 The real tables

| Table | Line | The columns this feature needs |
| --- | --- | --- |
| `lounges` | 752 | `is_open`, `status` (`pending/active/rejected/disabled/deleted`), `is_active`, `opening_time`, `closing_time`, `timezone`, `has_discount`, `discount_percentage`, `discount_expires_at`, `owner_id`, `allow_open_time_sessions` |
| `rooms` | 311 | `lounge_id`, `is_available`, `status` (`available/maintenance/occupied/deleted`), `room_type`, `is_active`, `space_type_id` |
| `bookings` | 182 | `booking_period` (generated tsrange), `status`, `confirmation_status`, `room_id`, `lounge_id`, `user_id`, `date`, `start_time`, `end_time`, `total_price`, `payment_status` |
| `promotions` | 719 | `lounge_id`, `room_id`, `is_active`, `expires_at`, `discount_type`, `discount_value`, `archived_at`, `deep_link` |
| `tournaments` | 475 | `lounge_id`, `status` (`draft → published → registration_open → …`), `tournament_starts_at`, `registration_closes_at`, `title_ar/title_en` |
| `favorites` | 1194 | `user_id`, `lounge_id` — **this is the existing "love"** |
| `profiles` | 1510 | `language` (`ar`/`en`), `is_active`, `is_banned`, `role` |
| `notifications` | 1368 | `user_id`, `lounge_id`, `type`, `title_ar/en`, `body_ar/en`, `metadata`, `is_read`, `push_status` |

`favorites` already has: PK on `id`, `UNIQUE (user_id, lounge_id)`, a partial unique
index `favorites_user_lounge_unique`, an index on `lounge_id`, FK to `auth.users`
(`ON DELETE CASCADE`) and FK to `lounges` (`ON DELETE CASCADE`).

### 2.2 Where a follow belongs — see Decision D1

`favorites` is the follow. I am not creating a parallel wishlist table.

### 2.3 Existing RLS and permission conventions

The pattern the schema actually follows, consistently:

- `ENABLE ROW LEVEL SECURITY` on every table, then per-operation policies.
- Ownership predicates written as `user_id = (SELECT auth.uid())` — the `SELECT` wrapper
  is deliberate so Postgres evaluates `auth.uid()` once, not per row. This appears
  everywhere: `20261207160000_…:258–281`, `baseline…schema.sql:32802–32900`.
- Policies are named in plain English sentences ("Users can view own devices").
- `TO authenticated` is specified in the baseline dump; the newer migration files omit
  it and rely on the default role set. I follow the newer file, since that is the most
  recent hand-written convention in `supabase/migrations/`.
- Reads that need joins or aggregates become `SECURITY DEFINER` RPCs with
  `SET search_path TO ''` and fully-qualified names; writes on user-owned tables are
  plain RLS-protected DML.
- Every new function gets `REVOKE ALL … FROM PUBLIC, anon` then an explicit
  `GRANT EXECUTE … TO authenticated, service_role`.
- Internal helpers live in the `private` schema (18 `private.*` tables exist in the
  baseline, lines 1891–2147).

### 2.4 Why the existing dedupe guards are not enough

`guard_duplicate_booking_notification` keys on
`user : booking : event : status : source : scheduled_for` inside a 5-minute window.
`guard_duplicate_event_notification` keys on `user : type : event : entity_id`, also
5 minutes. Both are **per-entity** dedupe. Neither can express "this user has had
three notifications from this lounge today", which is the actual risk here. I add a
separate frequency ledger rather than touching either guard.

### 2.5 Where the mute is recorded

A new table `public.lounge_follow_preferences`, keyed `(user_id, lounge_id)`.

**No row = followed with every type on.** That is the default and it is what
Decision D5 relies on. A row is only written when the user changes something. This
means: following costs one insert into `favorites` and nothing else, and a mute is
one small row — not a fan-out of defaults across every follow.

The producer reads it through `private.wishlist_follow_enabled(user, lounge, kind)`,
which returns `true` when no row exists.

---

## 3. The backend: what convention features follow

Two conventions coexist, and the split is clean:

- **Direct table access** for simple, user-scoped reads and writes. `favorites` uses
  this: `.from('favorites').select(...)`, `.upsert(...)`, `.delete()`
  (`lib/features/favorites/data/datasources/remote/favorites_remote_data_source.dart:28–100`).
- **RPC** for anything needing a join, an aggregate, pagination, or a server-enforced
  rule. `get_notifications_page`, `get_unread_notification_count`,
  `discover_lounges`, `get_lounge_booking_rooms`
  (`lib/features/home/data/datasources/remote/home_remote_data_source_impl.dart:102–198`).

I follow both, per case:

- per-lounge preference row → direct table read/write under RLS (it is a plain
  user-owned row, and this matches how `favorites` and `notification_settings` already
  behave);
- wishlist list with joined lounge data + preference flags → RPC;
- every producer and every frequency decision → SQL, in `private`.

Edge functions are **not** the right place for this. They are used for privileged
operations that need Auth admin or external HTTP (`create-lounge-owner`,
`delete-account`, `send-fcm-notification`). Notification *generation* in this codebase
is done in the database, in triggers. I keep it there.

---

## 4. The UI

Read the actual screens, not descriptions.

### 4.1 What exists

| Screen / component | Path |
| --- | --- |
| Lounge card (heart, top-start over the cover) | `lib/art_core/widgets/cards/lounge_card.dart:119–123` |
| The heart itself | `lib/art_core/widgets/lounge/lounge_favorite_button.dart` |
| Wishlist screen — already exists, called "المفضلة" | `lib/features/favorites/presentation/favorites_screen.dart` |
| Notification centre | `lib/features/notifications/presentation/notifications_screen.dart` |
| Notification row | `lib/features/notifications/presentation/widgets/notification_item.dart` |
| Bell + unread dot in the home header | `lib/features/home/presentation/widgets/home_header.dart:377–420` |
| Global notification settings | `lib/features/profile/presentation/settings/notification_settings_screen.dart` |
| Entry points to both | `lib/features/profile/presentation/profile/widgets/profile_menu_section.dart:43,80` |

Two findings that change the shape of the frontend work:

1. **The wishlist screen already exists.** `FavoritesScreen` already renders a
   `LoungeCard` grid with loading, error and empty states. I extend it — I do not add a
   second, near-identical screen.
2. **The lounge page has no heart at all.** `lounge_details_app_bar.dart` has a back
   button, a gallery action and a title, and no favourite affordance anywhere in
   `lib/features/lounge_details/`. That is a real gap and part of this feature.

### 4.2 The component pattern to match

- **Text**: always `AppText`, never raw `Text` (`AGENTS.md:84`). Copy lives in
  `AppStrings` (`lib/art_core/app_strings.dart`) plus `assets/lang/ar.json` and
  `assets/lang/en.json` — currently 900 keys each, in step.
- **Spacing**: `AppSizes` (`lib/art_core/theme/app_sizes.dart`), plus
  `spacing_extensions` (`16.verticalSpace`, `12.horizontalSpace`).
- **Scale**: `flutter_screenutil` — `.sp` for text, `.w`/`.h` for boxes, `.r` for radii.
- **Surfaces**: `PlaySpotSurfaceCard(borderRadius: 18, padding: EdgeInsets.zero)` for
  grouped settings blocks.
- **Section header**: uppercase `AppText`, 12sp, `w700`, `letterSpacing: 1.0`,
  `inkSecondary` — see `notification_settings_screen.dart:247` (`_buildSettingsGroup`).
- **Settings row**: `_buildActionTile` / `_buildSettingTile`
  (`notification_settings_screen.dart:275`, `:408`) — 34.w icon chip on `accentSoft`,
  56px min height, `Border(top: border)` between rows, `Switch.adaptive` with
  `activeTrackColor: colors.accent`.
- **Empty / error**: `AppStateView.empty(...)` / `AppStateView.error(onRetry: …)`
  (`lib/art_core/widgets/layout/app_state_view.dart`). There is also
  `SliverAppStateView` for sliver contexts.
- **Loading**: `AppLoader`.
- **Unread row emphasis**: `colors.accentSoft` fill + `accent` border at low alpha
  (`notification_item.dart:32–48`).
- **Direction**: `EdgeInsetsDirectional`, `PositionedDirectional`, `AlignmentDirectional`
  everywhere; chevrons flip on `context.locale.languageCode == 'ar'`.

### 4.3 Colour roles

`lib/art_core/theme/play_spot_theme.dart` — `PlaySpotColors` is a `ThemeExtension`
with `of(context)` and an `isDark` getter. Roles: `canvas`, `surface`,
`surfaceRaised`, `surfaceSunken`, `border`, `borderStrong`, `ink`, `inkSecondary`,
`inkMuted`, `accent`, `accentSoft`, `secondaryAccent`, `coral`, `success`, `warning`,
`danger`, `onAccent`, plus getters `successSoft`, `warningSoft`, `cardShadow`,
`surfaceSubtle`, `accentText`.

Accent is already `#4338CA` in light and `#6265F1` in dark — matching the brief. I add
no colour.

**One rule I am imposing on myself:** the heart uses `colors.danger` today
(`lounge_favorite_button.dart:45`). Danger red is also the error/cancel colour. I am
keeping it — changing the heart colour would be an unrequested visual change to an
existing component — but I am flagging it in §6 because it is arguably wrong.

---

## 5. Money paths this feature touches

Listed, not modified.

| Path | Why it is adjacent | Change |
| --- | --- | --- |
| `bookings.total_price`, `discount_amount`, `pricing_snapshot` | attribution reads the booking that resulted | **read only**, plus one `AFTER INSERT` trigger that writes to my own table |
| `payments` | none | untouched |
| `user_vouchers` | an "offer" notification may mention a voucher | untouched, no voucher is created or consumed |
| `payouts`, `shift_payments`, `payout_audit_logs` | none | untouched |
| `private.booking_money_movements` | none | untouched |
| checkout RPCs (`create_my_booking_checkout`, `complete_booking_payment`, …) | none | untouched |

**No notification in this feature states a price.** Offer copy quotes a *percentage*
read from `lounges.discount_percentage` or `promotions.discount_value` at the moment
the trigger fires, and links to the lounge page, where the authoritative quote is
computed. A notification must never be the thing that promises an amount.

---

## 6. Decisions

Every one of these is a judgement call. Each is flagged so it can be overruled
without unpicking the rest.

### D1 — Following is the love. One object, not two. `[DECISION — correctable]`

**Decision.** A follow *is* a `public.favorites` row. There is no separate wishlist
table and no second heart.

**Why.** `favorites` already exists with the right shape (`UNIQUE (user_id, lounge_id)`,
cascade on lounge delete), the right RLS, and a heart on the card that already writes
to it. A second object would mean two hearts on one card, two sources of truth for
"do I like this", and a user who taps the heart and is still notified. The brief asks
whether they are the same object; making them different objects creates a bug where
un-loving a lounge keeps notifying you.

**Consequence.** I add `favorites.created_at` (nullable, `DEFAULT now()`) so frequency
rules and "new follow" logic have a start time. That is the only column added to an
existing table.

**If overruled** — say follows should be a separate thing from favourites — the
preference table and every producer already key on `(user_id, lounge_id)`, so the only
change is swapping the membership check from `favorites` to the new table.

### D2 — What a "good time slot" is, in numbers. `[DECISION — correctable]`

A slot qualifies when **all** of these hold:

| Condition | Value | Where it comes from |
| --- | --- | --- |
| Inside the lounge's opening hours | `opening_time … closing_time`, overnight handled | `lounges` |
| Inside the user's habitual window | modal 2-hour bucket of their last **10** bookings at that lounge; fallback **18:00–22:00** local when they have fewer than **3** bookings there | `bookings` |
| Scarce, not empty | the lounge is **≥ 60 %** booked for that hour on that date | `bookings` for that `(lounge_id, date)` |
| Bookable lead time | starts between **45 minutes** and **72 hours** from now | now() |
| Long enough to be worth it | a contiguous free run of **≥ 60 minutes** (or `open_time_minimum_minutes` if larger) | `rooms`, `bookings` |
| Not in quiet hours | not between **22:00 and 09:00** lounge-local | `lounges.timezone` |

The 60 % scarcity floor is doing real work: it is what stops a dormant lounge from
generating "we're empty, come back" noise. A lounge with nothing booked is *not* a
good slot, it is a marketing blast, and this feature does not send those.

### D3 — What a "good offer" is, in numbers. `[DECISION — correctable]`

An offer qualifies when it is **active** (`is_active`, `archived_at IS NULL`), not
expired, attached to a followed lounge, and either:

- a `lounges.discount_percentage` of **≥ 15 %**, or
- a `promotions` row with `discount_type = 'percentage'` and `discount_value ≥ 15`, or
  `discount_type` is a fixed amount worth **≥ 15 %** of the lounge's cheapest hourly
  rate.

Plus: at least **24 hours** of validity remaining, and it applies to a room the user
has booked before (or to any room, if they have never booked there).

One offer notification per lounge per **7 days**, regardless of how many offers the
lounge publishes.

### D4 — Frequency, caps and priority. `[DECISION — correctable]`

| Rule | Value |
| --- | --- |
| Between two notifications from the same lounge | **≥ 24 h** |
| From one lounge, rolling 7 days | **≤ 3** |
| To one user, per local day (all lounges) | **≤ 3** |
| To one user, rolling 7 days (all lounges) | **≤ 10** |
| Priority arbitration window | **60 min** |
| Quiet hours | **22:00–09:00** lounge-local, dropped not queued |

**Priority when several fire at once** — highest wins, the rest are dropped:

| Rank | Kind | Reason |
| --- | --- | --- |
| 50 | `good_slot` | most likely to end in a booking |
| 40 | `offer` | direct price motivation on hours they already use |
| 30 | `room_type_free` | they have a preference; it just freed up |
| 20 | `tournament` | community, lower booking intent |
| 10 | `lounge_open` | ambient, weakest |

Within the 60-minute arbitration window, a dispatch is dropped if a wishlist
notification of **equal or higher** rank already went out to that user. Nothing is
queued for later: a queued "free slot tonight" is stale by the time it is read, which
is worse than not sending it.

### D5 — Defaults on a new follow. `[DECISION — correctable]`

**On, every type, push on, no quiet start.** Exactly as instructed.

What that means in practice: following one lounge can produce **at most one
notification per 24 hours and three per week**, and only when one of the five events
actually happened at a level that clears D2/D3. Following twenty lounges still
produces **at most three notifications a day and ten a week** in total. The ceiling is
per-user, not per-lounge, so following more does not scale the noise.

What stops it becoming noise, in order of effect:
1. the 60 % scarcity floor (no "we're empty" blasts);
2. the 24-hour per-lounge gap;
3. the 3/day and 10/week per-user ceiling;
4. quiet hours;
5. the copy rules in D8.

### D6 — What a switch-off records, and what it means. `[DECISION — correctable]`

**Recorded as** a row in `lounge_follow_preferences` with the specific `notify_*`
flag set false, plus `updated_at`. An append-only line is also written to
`wishlist_notification_events` with `outcome = 'muted'` so a mute is visible in
hindsight rather than only as a current boolean.

**Muting one type does not quieten the rest.** The flags are independent. There is no
"muted everything because you muted offers" cascade — that would be a dark pattern in
reverse, deciding for the user what they meant.

**Muting does not unfollow.** The lounge stays in the wishlist. A user who mutes is
still a customer and still wants the list; the list is the bookmark, the notifications
are the interruption.

**Muting does not feed back into frequency.** A muted type is suppressed, not counted
against the caps of the types that are still on. Muting is not punished and not
rewarded; it is obeyed.

**What is never done with it:**
- never re-prompt to turn notifications back on;
- never reset to on at app update, re-login, or re-follow;
- never used as a negative signal in ranking or copy;
- never mentioned in another notification ("you turned off offers…").
- never applied as a reason to remove the lounge from the wishlist.

### D7 — Lounge closes, changes hands, or goes quiet. `[DECISION — correctable]`

| Situation | What happens |
| --- | --- |
| `status` moves off `active`, or `is_active` false | producers stop. The lounge stays in the wishlist, shown with its existing closed styling (`LoungeStatusBadge`, `lounge_closed_banner.dart`). **Never silently removed** — removing a user's bookmark because the lounge had a bad month is not ours to decide. |
| Lounge reopens | one `lounge_open` notification, subject to the 24-hour gap. Not a "we're back!" campaign. |
| Changes hands (`lounges.owner_id` changes) | follow is kept, notifications suppressed for **14 days**, **no notification about the handover**. The new owner's offers are then treated as new offers under D3. Sending "under new management" is exactly the kind of message that gets an app deleted. |
| Nothing for weeks | nothing is sent. No re-engagement, no "we miss you", no digest. Dormancy is not an event. |

### D8 — Copy rules. `[DECISION — correctable]`

Five sentences, each under 90 characters in Arabic, naming the lounge and the one
concrete thing that changed. Never "don't miss out", never urgency that is not real,
never a countdown that resets. Arabic and English both required — the schema enforces
this (`enforce_bilingual_notification`), which is a useful guard against writing
Arabic-only copy.

| Kind | Arabic | English |
| --- | --- | --- |
| `good_slot` | «{الصالة} فيها فاضي {الوقت} النهارده» | "{Lounge} has a free room at {time} today" |
| `offer` | «{الصالة} عليها خصم {٪} على الساعة» | "{Lounge} has {n}% off the hourly rate" |
| `tournament` | «بطولة جديدة في {الصالة}» | "New tournament at {Lounge}" |
| `room_type_free` | «{نوع الغرفة} فضيت في {الصالة}» | "A {room type} just freed up at {Lounge}" |
| `lounge_open` | «{الصالة} فتحت» | "{Lounge} is open now" |

---

## 7. What I built

- **4 migrations**, additive only:
  - `20261209120000_wishlist_follow_preferences.sql` — `favorites.created_at`
    (nullable), `public.lounge_follow_preferences`, its `updated_at` trigger, and
    SELECT-only RLS.
  - `20261209120100_wishlist_notification_events.sql` — the append-only ledger
    (`wishlist_notification_events`) and `wishlist_booking_attributions`. Both
    RLS-enabled; the ledger is SELECT-own, the attribution table has **no policies
    at all** so only `service_role` and `SECURITY DEFINER` code can reach it.
  - `20261209120200_wishlist_notification_producers.sql` — `'wishlist'` added to
    `is_allowed_notification_type()` (52 → 53, nothing dropped), the dispatch gate
    `private.wishlist_dispatch(...)`, four producers and their triggers, the
    booking-attribution trigger, the good-slot scanner, and its `pg_cron` job.
  - `20261209120300_wishlist_read_write_contract.sql` — `get_my_wishlist`,
    `get_my_follow_preferences`, `set_my_follow_preferences`, `set_my_follow_type`,
    `mute_my_lounge_notifications`.
- **One new trigger on an existing table**: `AFTER INSERT ON public.bookings` →
  attribution. It writes only to my own table, never mutates the booking, and its
  body is wrapped so a failure cannot block a booking.
- **Flutter**: heart and follow-settings bell on the lounge page (the card already
  had a heart), follow-aware wishlist screen with a muted badge, a per-lounge
  notification settings screen, a mute action on the notification itself, and
  empty/loading/error/offline states for each surface.
- **Tests**: 26 new (`test/unit/favorites/wishlist_follow_test.dart`,
  `test/unit/favorites/lounge_notification_settings_screen_test.dart`) covering the
  preference model, the wishlist-notification type mapping, and the cubit's
  optimistic-write-and-revert behaviour. No SQL test was added that could run — see
  §9.

## 8. Shared code I touched, and why

| File | Change | Why it was unavoidable |
| --- | --- | --- |
| `public.favorites` | added nullable `created_at` | frequency rules need a follow start time; nullable so there is no rewrite and no backfill |
| `public.bookings` | added `AFTER INSERT` trigger | attribution must be recorded at booking creation; a read-time join would scan `bookings` on every analytics query |
| `public.notifications` | nothing structural; new rows use `type='wishlist'` | the pipeline, guards, webhook and realtime are reused as-is rather than duplicated |
| `lib/features/favorites/*` | extended (model, data source, repo, cubit, state, screen) | the wishlist screen already lives here; a second screen would duplicate it |
| `lib/features/favorites/presentation/lounge_notification_settings_screen.dart` | new screen, reuses `FavoritesCubit` | a second cubit would let the wishlist and the per-lounge screen disagree about the mute |
| `lib/art_core/router/app_router.dart`, `router_keys.dart` | 1 route, added to `_protectedRoutes` | the per-lounge settings screen needs a route |
| `assets/lang/{ar,en}.json`, `app_strings.dart` | 32 keys each, both languages | copy; JSON re-validated and key counts matched |
| `lib/features/lounge_details/.../lounge_details_app_bar.dart` | added heart + bell to `actions` | the lounge page had no follow state at all |
| `lib/features/lounge_details/.../lounge_hero_header.dart` | photo gallery control moved from `top: padding.top + 12` to `padding.top + kToolbarHeight + 8` | **I caused a collision**: the gallery control and the new header actions both occupied the end corner and overlapped by ~40 px. Measured in the visual test, then fixed. The gallery stays on the photo, just clear of the actions row. |
| `lib/features/profile/.../notification_settings_screen.dart` | now uses the two extracted widgets; new "wishlist" entry at the **bottom** | the two row builders were private; extracting them was cheaper than copying. The entry sits last on purpose — placing it first pushed the "notifications are turned off" warning below the fold on a 390×844 screen, which is exactly the wrong priority. |
| `lib/art_core/widgets/settings/settings_group.dart`, `settings_switch_tile.dart` | **new**, extracted from the settings screen | one settings visual language, not two. `SettingsSwitchTile` gained an additive `showStoredValueWhenDisabled` flag (default `false`, so the settings screen is byte-for-byte unchanged in behaviour); the per-lounge screen sets it `true`, because a muted lounge does not rewrite its types and drawing them all as off would misreport what the user gets back. |
| `lib/features/notifications/data/models/notification_model.dart` | added `NotificationType.wishlist` + an exact-match branch before the `contains` scans | without the exact check, a wishlist offer or tournament row would be swallowed by the generic `offer` / `tournament` branches |
| `lib/features/notifications/.../notification_item.dart`, `notifications_screen.dart` | optional mute affordance, wishlist tap handling, confirm sheet | "reachable in one tap from the notification itself" |
| `lib/core/supabase/database_types.g.dart` | regenerated | the repo's `--check` test fails on a stale schema file; regenerating is the only correct response |

Everything else is new files. **No DI registration was needed** — the per-lounge
screen reuses the existing `FavoritesCubit`, so `lib/core/di.dart` is untouched.

Test files touched: `test/widgets/lounge_details_visual_test.dart` (harness now
provides a mocked `FavoritesCubit`, since the header reads it; one assertion changed
from `expect(bar.actions, isNull)` to "the actions contain no gallery action" —
the bar legitimately has actions now, and the test's real intent is preserved),
plus new `test/support/mock_favorites_cubit.dart`.

## 9. Verification: what ran, what did not

**Ran, and green:**

- `dart format --output=none --set-exit-if-changed lib test` → 0 changed.
- `flutter analyze --no-pub --fatal-infos` → **No issues found.**
- `flutter test` → **867 passed, 4 skipped, 0 failed** (the 4 skips are pre-existing).

I checked the 74 failures my first full run produced against a clean `origin/dev`
worktree rather than assuming they were environmental: all 74 passed there, so all
74 were mine, and all 74 are now fixed (stale generated types, the settings-screen
layout regression, and the provider/collision issues in the lounge-header tests).

Getting to a real test run needed a cache repair: the pub cache at
`D:\flutter_pub_cache` had 22 package directories that existed but were **empty**
(interrupted downloads), so `flutter analyze` reported ~45 `uri_does_not_exist`
errors for `firebase_core`, `connectivity_plus`, `share_plus`, `app_links` and
others. `pub get` considered them satisfied until the empty directories were
removed and the packages re-fetched. Worth knowing if it recurs on another machine.

**Did not run, and must not be read as working:**

1. **No database was contacted, so no SQL in this PR is executed.** The migrations
   are written from the baseline dump and the existing migrations. They have **not**
   been applied and the SQL tests are **not run** — Phase 1 forbids it. What I could
   check statically, I did: every file has one `BEGIN`/`COMMIT` pair and balanced
   `$function$`/`$schedule$` tags, and the `is_allowed_notification_type` rewrite
   drops none of the 52 existing values. Treat every migration as unproven until
   Phase 2. This is the single biggest caveat in this PR.
2. **No end-to-end path was exercised.** No push was sent, no cron job fired, no
   trigger ran. The Flutter tests use mocked repositories, so they prove the UI's
   contract with the repository, not that the RPCs behave.
3. **The good-slot scanner's cost is unmeasured.** I cannot `EXPLAIN` it without a
   database. It is written set-based with a 3-day horizon and `LIMIT 200`, but that
   is an argument, not a measurement.

## 10. Open, worth a decision later

1. **`favorites` may contain duplicate-looking rows.** There is both a table-level
   `UNIQUE (user_id, lounge_id)` and a partial unique index on the same columns. That
   is harmless for me (I rely on `ON CONFLICT (user_id, lounge_id)`), but it is
   redundant and worth a cleanup ticket.
2. **`get_notifications_page` does not filter by user settings.** I did not change it.
   If the intent is that muting a type also hides it from the centre, that is a
   separate decision with a migration and a backfill question attached.
3. **The heart uses `colors.danger`.** Existing behaviour, kept. Flagging it because
   red is also the error colour and the brief gives an accent.
4. **Occupancy is computed from `bookings` at scan time.** The 60 % rule reads
   `(lounge_id, date)` — covered by `idx_bookings_lounge_date_room`. If the scanner
   turns out to be expensive at real volume, the fix is a precomputed nightly demand
   table, which I have not built because I cannot measure without a database.
5. **`rooms.room_type` is free text** with a default of `'standard'` and no check
   constraint. "A room type they like" therefore matches on the literal string. If
   room types are really driven by `space_types`, the matching rule should move there.
6. **Time zone of "today".** I use `lounges.timezone`, defaulting to
   `Africa/Cairo`. A user travelling to another city will get "today" in the lounge's
   time zone, which I think is correct, but it is a decision worth confirming.
7. **The notification settings screen has no "off means off" affordance for the
   wishlist.** The new entry is a door to the wishlist, not a master switch for
   wishlist notifications as a class. If a global wishlist kill-switch is wanted, that
   is a different feature with a different data model (one row per user, not per
   lounge).

