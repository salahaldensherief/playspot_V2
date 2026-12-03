// End-to-End Authenticated Contract & Workflow Verification for PlaySpot Local Acceptance Lab.
// Tests all 5 roles, 2 branches, room occupancy, room-first booking, open-time & fixed sessions,
// shift enforcement, payment-proof separation, atomic cash collection + replay, and RBAC denials.
// Preserves resulting bookings, audit and ledgers. Never calls the legacy reset.
import assert from 'node:assert/strict';
import { readFile, writeFile, mkdir } from 'node:fs/promises';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { randomUUID } from 'node:crypto';

const __dirname = dirname(fileURLToPath(import.meta.url));
const LAB_ROOT = process.env.PLAYSPOT_EVIDENCE_DIR ?? 'D:/PlaySpotReleaseDelivery/20261112/rc-api';
const PRIVATE_DIR =
  process.env.PLAYSPOT_PRIVATE_DIR ??
  '\\\\wsl.localhost\\PlaySpotAcceptance20261030\\opt\\playspot-dev-clean-20261031\\private';

async function loadJson(path) {
  return JSON.parse((await readFile(path, 'utf8')).replace(/^\uFEFF/, ''));
}

const status = await loadJson(resolve(PRIVATE_DIR, 'status.json'));
const labAccounts = await loadJson(resolve(PRIVATE_DIR, 'lab-accounts.json'));
const labFixture = await loadJson(resolve(PRIVATE_DIR, 'lab-fixture.json'));
const IDS = labFixture.ids;
const base = status.API_URL;
assert.ok(['http://127.0.0.1:56821', 'http://127.0.0.1:56921', 'http://127.0.0.1:57021', 'http://127.0.0.1:57121'].includes(base), 'Explicit isolated Lab URL required');

async function callApi(path, token, body, method = 'POST') {
  const res = await fetch(base + path, {
    method,
    redirect: 'error',
    headers: {
      apikey: status.ANON_KEY,
      Authorization: 'Bearer ' + token,
      'Content-Type': 'application/json',
    },
    body: body !== undefined ? JSON.stringify(body) : undefined,
    signal: AbortSignal.timeout(20000),
  });
  const text = await res.text();
  let data = null;
  try {
    data = text ? JSON.parse(text) : null;
  } catch (_) {
    data = text;
  }
  if (!res.ok) {
    throw Object.assign(
      new Error(data?.message ?? data?.msg ?? `HTTP ${res.status}`),
      {
        http: res.status,
        code: data?.code,
        details: data?.details,
      },
    );
  }
  return data;
}

const tokens = {};
const rpc = (persona, name, params = {}) =>
  callApi(`/rest/v1/rpc/${name}`, tokens[persona], params, 'POST');
const restGet = (persona, queryPath) =>
  callApi(`/rest/v1/${queryPath}`, tokens[persona], undefined, 'GET');

const report = {
  verifiedAt: new Date().toISOString(),
  environment: base,
  checks: {},
};

try {
  // 1. Authenticate all 5 personas and verify get_my_profile
  const authChecks = {};
  for (const acc of labAccounts) {
    const login = await callApi(
      '/auth/v1/token?grant_type=password',
      status.ANON_KEY,
      { email: acc.email, password: acc.password },
    );
    assert.equal(login.user.id, acc.id);
    tokens[acc.persona] = login.access_token;

    const profile = await rpc(acc.persona, 'get_my_profile');
    assert.equal(profile.id, acc.id);
    authChecks[acc.persona] = {
      id: acc.id,
      email: acc.email,
      profileRole: profile.role,
      loungeId: profile.lounge_id ?? null,
      authenticated: true,
    };
  }
  report.checks.authentication = authChecks;

  // 2. Branch Selection & Multi-Branch Isolation (Branch A vs Branch B)
  const ownerLounges = await restGet(
    'owner',
    `lounges?owner_id=eq.${authChecks.owner.id}&select=id,name,branch_name,is_main_branch,parent_lounge_id,allow_open_time_sessions&order=is_main_branch.desc`,
  );
  assert.equal(ownerLounges.length, 2, 'Owner must have 2 Lab branches');
  const branchA = ownerLounges.find((l) => l.id === IDS.branchA);
  const branchB = ownerLounges.find((l) => l.id === IDS.branchB);
  assert.ok(branchA && branchA.is_main_branch === true);
  assert.ok(branchB && branchB.parent_lounge_id === IDS.branchA);

  const branchBRooms = await restGet(
    'owner',
    `rooms?lounge_id=eq.${IDS.branchB}&select=id,name,status`,
  );
  const branchBBookings = await rpc('owner', 'get_lounge_bookings_page', {
    p_lounge_id: IDS.branchB,
    p_page: 1,
    p_page_size: 20,
  });
  assert.equal(branchBRooms.length, 1);
  assert.equal(branchBBookings.length, 0, 'Branch B must demonstrate clean empty state for bookings');

  report.checks.branchSelectionAndIsolation = {
    ownerBranchCount: ownerLounges.length,
    mainBranch: { id: branchA.id, name: branchA.name, allowOpenTime: branchA.allow_open_time_sessions },
    secondBranch: {
      id: branchB.id,
      name: branchB.name,
      parentLoungeId: branchB.parent_lounge_id,
      roomCount: branchBRooms.length,
      bookingsCount: branchBBookings.length,
    },
  };

  // 3. Room Occupancy, Room-First Architecture & Activity Pricing in Branch A
  const branchARooms = await restGet(
    'cashier',
    `rooms?lounge_id=eq.${IDS.branchA}&select=id,name,status,is_available,hourly_rate,open_time_enabled&order=name.asc`,
  );
  assert.equal(branchARooms.length, 6, 'Branch A must have 6 rooms');
  const statusCounts = branchARooms.reduce((acc, r) => {
    acc[r.status] = (acc[r.status] ?? 0) + 1;
    return acc;
  }, {});
  assert.equal(statusCounts.occupied, 2);
  assert.equal(statusCounts.available, 3);
  assert.equal(statusCounts.maintenance, 1);

  const room1Pricing = await rpc('owner', 'get_room_activity_pricing', {
    p_room_id: IDS.room1VipOccupiedFixed,
  });
  assert.equal(room1Pricing.mode, 'mixed');

  const room3Activities = await restGet(
    'cashier',
    `room_activities?room_id=eq.${IDS.room3MajlisNoActivities}&select=activity_type_id`,
  );
  assert.equal(
    room3Activities.length,
    0,
    'Room 3 must have zero activities to prove Room-First architecture',
  );

  report.checks.roomsAndActivities = {
    totalRoomsBranchA: branchARooms.length,
    statusCounts,
    room1PricingMode: room1Pricing.mode,
    room1ActivitiesConfigured: room1Pricing.activities?.length ?? 0,
    room3AssignedActivitiesCount: room3Activities.length,
  };

  // 4. Live Operations & Active Sessions Counter
  const branchABookingsRaw = await rpc('cashier', 'get_lounge_bookings_page', {
    p_lounge_id: IDS.branchA,
    p_page: 1,
    p_page_size: 25,
  });
  const branchABookingsPage = branchABookingsRaw.map((row) => row.data ?? row);
  const activeSessions = branchABookingsPage.filter(
    (b) => b.status === 'in_progress',
  );
  assert.equal(
    activeSessions.length,
    2,
    'Branch A must have 2 active in_progress sessions at baseline (1 fixed, 1 open-time)',
  );

  report.checks.liveOperationsBaseline = {
    totalBookingsInPage: branchABookingsPage.length,
    activeSessionsCount: activeSessions.length,
    activeSessionIds: activeSessions.map((b) => ({
      id: b.id,
      roomName: b.room_name,
      isOpenTime: b.is_open_time,
      paymentStatus: b.payment_status,
    })),
  };

  // 5. Room-First Booking Creation (Customer books Room 3 which has 0 activities!) + Session Start & Complete
  const futureStart = new Date(
    Math.ceil((Date.now() + 120000) / 60000) * 60000,
  );
  const futureEnd = new Date(futureStart.getTime() + 60 * 60000);
  const cairoFormat = (d) =>
    new Intl.DateTimeFormat('sv-SE', {
      timeZone: 'Africa/Cairo',
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit',
      hour12: false,
    })
      .format(d)
      .replace(' ', 'T');

  const hold = await rpc('customer', 'acquire_booking_hold', {
    p_room_ids: [IDS.room3MajlisNoActivities],
    p_start_at: cairoFormat(futureStart),
    p_end_at: cairoFormat(futureEnd),
    p_hold_minutes: 10,
  });
  assert.ok(hold.hold_token);

  const roomRequests = [
    {
      room_id: IDS.room3MajlisNoActivities,
      play_mode: 'single',
      extra_controllers: 0,
    },
  ];
  const quote = await rpc('customer', 'quote_my_booking_checkout', {
    p_hold_token: hold.hold_token,
    p_room_requests: roomRequests,
    p_extra_items: [],
    p_voucher_code: null,
  });
  assert.equal(Number(quote.final_total), 70);

  const createdCheckout = await rpc('customer', 'create_my_booking_checkout', {
    p_hold_token: hold.hold_token,
    p_room_requests: roomRequests,
    p_extra_items: [],
    p_voucher_code: null,
    p_payment_method: 'cash',
    p_sender_wallet_phone: null,
    p_receipt_url: null,
  });
  const roomFirstBookingId = createdCheckout.primary_booking_id;
  await mkdir(LAB_ROOT, {recursive:true});
  await writeFile(resolve(LAB_ROOT, 'created-booking.json'), JSON.stringify({bookingId:roomFirstBookingId}));
  assert.ok(roomFirstBookingId);

  // Cashier starts and completes the new Room-First session
  const startedSession = await rpc('cashier', 'start_booking_session', {
    p_booking_id: roomFirstBookingId,
  });
  assert.equal(startedSession.success, true);

  const completedSession = await rpc('cashier', 'complete_booking_session', {
    p_booking_id: roomFirstBookingId,
    p_action_by: authChecks.cashier.id,
  });
  assert.equal(completedSession.status, 'completed');
  assert.equal(
    completedSession.payment_status,
    'unpaid',
    'Ending a session must NOT mark an unpaid booking as paid',
  );

  // Cashier also completes the active Open-Time session (Booking 2) to verify server open-time billing
  const completedOpenTime = await rpc('cashier', 'complete_booking_session', {
    p_booking_id: IDS.booking2ActiveOpenTime,
    p_action_by: authChecks.cashier.id,
  });
  assert.equal(completedOpenTime.status, 'completed');
  assert.equal(completedOpenTime.payment_status, 'unpaid');
  assert.ok(Number(completedOpenTime.final_total) > 0);

  report.checks.roomFirstBookingAndSessionLifecycle = {
    roomFirstBookingId,
    quotedPriceEgp: Number(quote.final_total),
    startedSessionStatus: startedSession.status ?? 'in_progress',
    completedSessionStatus: completedSession.status,
    completedSessionPaymentStatus: completedSession.payment_status,
    openTimeCompletedFinalTotalEgp: Number(completedOpenTime.final_total),
    openTimeCompletedPaymentStatus: completedOpenTime.payment_status,
  };

  // 6. Cashier Shift Requirements (Open vs Closed Shift Enforcement)
  const currentShiftRes = await rpc('cashier', 'get_current_shift', {
    p_lounge_id: IDS.branchA,
  });
  const currentShift = Array.isArray(currentShiftRes)
    ? currentShiftRes[0]
    : currentShiftRes;
  const activeShiftId = currentShift.shift_id ?? currentShift.id;
  assert.equal(activeShiftId, IDS.shiftOpen);
  assert.equal(currentShift.has_active_shift, true);

  // Attempting cash collection against a CLOSED shift must be rejected!
  await assert.rejects(
    rpc('cashier', 'checkout_booking_cash_atomic', {
      p_booking_id: IDS.booking4CompletedUnpaidCash,
      p_shift_id: IDS.shiftClosed,
      p_amount_minor: null,
      p_operation_id: randomUUID(),
    }),
    (err) => err.http === 400 || err.http === 409 || err.code === '55000' || err.code === '22023',
    'Collection against a closed shift must be rejected',
  );

  report.checks.cashierShiftEnforcement = {
    activeOpenShiftId: activeShiftId,
    closedShiftId: IDS.shiftClosed,
    collectionOnClosedShiftRejected: true,
  };

  // 7. Payment-Proof Separation (Uploaded Receipt != Verified Payment until verify_booking_deposit_transfer)
  const beforeTransferVerify = (
    await restGet(
      'cashier',
      `bookings?id=eq.${IDS.booking5PendingTransferProof}&select=id,payment_status,deposit_required,deposit_amount,deposit_paid,receipt_url`,
    )
  )[0];
  assert.ok(beforeTransferVerify.receipt_url);
  assert.equal(beforeTransferVerify.deposit_paid, false);
  assert.equal(beforeTransferVerify.payment_status, 'unpaid');

  const depositOpId = randomUUID();
  const verifyDepositReceipt = await rpc(
    'cashier',
    'verify_booking_deposit_transfer',
    {
      p_booking_id: IDS.booking5PendingTransferProof,
      p_shift_id: IDS.shiftOpen,
      p_operation_id: depositOpId,
      p_evidence_reference: 'INSTAPAY-REF-20261110-9901',
      p_funds_holder: 'lounge',
    },
  );
  assert.equal(verifyDepositReceipt.booking_id, IDS.booking5PendingTransferProof);
  assert.equal(verifyDepositReceipt.collected_minor, 3000);
  assert.equal(verifyDepositReceipt.replayed, false);

  const verifyDepositReplay = await rpc(
    'cashier',
    'verify_booking_deposit_transfer',
    {
      p_booking_id: IDS.booking5PendingTransferProof,
      p_shift_id: IDS.shiftOpen,
      p_operation_id: depositOpId,
      p_evidence_reference: 'INSTAPAY-REF-20261110-9901',
      p_funds_holder: 'lounge',
    },
  );
  assert.equal(verifyDepositReplay.replayed, true);

  const afterTransferVerify = (
    await restGet(
      'cashier',
      `bookings?id=eq.${IDS.booking5PendingTransferProof}&select=id,payment_status,deposit_paid`,
    )
  )[0];
  assert.equal(afterTransferVerify.deposit_paid, true);
  assert.equal(afterTransferVerify.payment_status, 'partial');

  report.checks.paymentProofSeparation = {
    bookingId: IDS.booking5PendingTransferProof,
    beforeVerification: {
      hasReceiptUrl: Boolean(beforeTransferVerify.receipt_url),
      depositPaid: beforeTransferVerify.deposit_paid,
      paymentStatus: beforeTransferVerify.payment_status,
    },
    afterVerification: {
      depositPaid: afterTransferVerify.deposit_paid,
      paymentStatus: afterTransferVerify.payment_status,
      collectedMinor: verifyDepositReceipt.collected_minor,
      idempotentReplayVerified: verifyDepositReplay.replayed === true,
    },
  };

  // 8. Role/Branch Restrictions (Permission-Denied States for Restricted Staff & Customer)
  await assert.rejects(
    rpc('staff', 'checkout_booking_cash_atomic', {
      p_booking_id: IDS.booking4CompletedUnpaidCash,
      p_shift_id: IDS.shiftOpen,
      p_amount_minor: null,
      p_operation_id: randomUUID(),
    }),
    (err) => err.http === 403 || err.code === '42501',
    'Restricted staff without billing_checkout must be denied cash collection',
  );

  await assert.rejects(
    rpc('staff', 'set_staff_permission', {
      p_lounge_id: IDS.branchA,
      p_target_user_id: authChecks.staff.id,
      p_permission_key: 'billing_checkout',
      p_is_enabled: true,
    }),
    (err) => err.http === 403 || err.code === '42501',
    'Restricted staff must be denied privilege escalation',
  );

  await assert.rejects(
    rpc('customer', 'checkout_booking_cash_atomic', {
      p_booking_id: IDS.booking4CompletedUnpaidCash,
      p_shift_id: IDS.shiftOpen,
      p_amount_minor: null,
      p_operation_id: randomUUID(),
    }),
    (err) => err.http === 403 || err.code === '42501',
    'Customer must be denied cash collection',
  );

  const staffPermissions = await rpc('staff', 'get_my_permissions', {
    p_lounge_id: IDS.branchA,
  });
  const staffMap = Object.fromEntries(
    staffPermissions.map((p) => [p.permission_key, p.is_enabled]),
  );
  assert.equal(staffMap['bookings.view'], true);
  assert.equal(staffMap['rooms_view_status'], true);
  assert.equal(staffMap['billing_checkout'], false);
  assert.equal(staffMap['bookings.manage'], false);

  report.checks.roleAndBranchRestrictions = {
    restrictedStaffDeniedCashCollection: true,
    restrictedStaffDeniedSelfEscalation: true,
    customerDeniedCashCollection: true,
    restrictedStaffEffectiveSample: {
      'bookings.view': staffMap['bookings.view'],
      rooms_view_status: staffMap['rooms_view_status'],
      'bookings.manage': staffMap['bookings.manage'],
      billing_checkout: staffMap['billing_checkout'],
    },
  };

  // 9. Authorized Cash Collection & Idempotent Replay (Cashier collects Booking 4)
  const cashOpId = randomUUID();
  const cashReceipt = await rpc('cashier', 'checkout_booking_cash_atomic', {
    p_booking_id: IDS.booking4CompletedUnpaidCash,
    p_shift_id: IDS.shiftOpen,
    p_amount_minor: null,
    p_operation_id: cashOpId,
  });
  assert.equal(cashReceipt.booking_id, IDS.booking4CompletedUnpaidCash);
  assert.equal(cashReceipt.collected_minor, 9000);

  const cashReplay = await rpc('cashier', 'checkout_booking_cash_atomic', {
    p_booking_id: IDS.booking4CompletedUnpaidCash,
    p_shift_id: IDS.shiftOpen,
    p_amount_minor: null,
    p_operation_id: cashOpId,
  });
  assert.equal(cashReplay.replayed, true);
  assert.equal(cashReplay.movement_id, cashReceipt.movement_id);

  report.checks.authorizedCashCollection = {
    bookingId: IDS.booking4CompletedUnpaidCash,
    shiftId: IDS.shiftOpen,
    collectedMinor: cashReceipt.collected_minor,
    movementId: cashReceipt.movement_id,
    idempotentReplayVerified: cashReplay.replayed === true,
  };

  report.resetToBaselineAfterVerification = false;
  await mkdir(resolve(LAB_ROOT, 'evidence'), { recursive: true });
  const reportPath = resolve(
    LAB_ROOT,
    'evidence',
    'api_workflow_verification_report.json',
  );
  await writeFile(reportPath, JSON.stringify(report, null, 2));
  console.log(
    JSON.stringify(
      {
        ok: true,
        message:
          'Local contract categories verified; resulting synthetic state preserved.',
        reportPath,
      },
      null,
      2,
    ),
  );
} catch (err) {
  console.error('Verification failed:', err.http ?? '', err.code ?? '', err.message);
  process.exitCode = 1;
}
