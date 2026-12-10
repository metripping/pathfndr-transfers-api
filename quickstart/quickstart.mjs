#!/usr/bin/env node
// TransferPlatform API quickstart (Node.js 18+, built-in fetch, no dependencies).
//
// Runs the full sandbox flow: search -> recheck -> book -> booking details -> cancel.
// The sandbox only reaches the providers' test systems: nothing is charged and no real ride is booked.
//
// Usage:
//   export TP_API_KEY="tp_test_..."          // your sandbox key, never commit it
//   node quickstart/quickstart.mjs
//
// Optional: TP_BASE_URL (default https://transfers-sandbox.pathfndr.io), TP_DAYS_AHEAD (default 30).

const SANDBOX_URL = "https://transfers-sandbox.pathfndr.io";
const API_KEY = process.env.TP_API_KEY;
const BASE_URL = (process.env.TP_BASE_URL || SANDBOX_URL).replace(/\/+$/, "");
const DAYS_AHEAD = Number(process.env.TP_DAYS_AHEAD || 30);

if (!API_KEY) {
  console.error("Set TP_API_KEY to your sandbox key (tp_test_...).");
  process.exit(1);
}
if (BASE_URL !== SANDBOX_URL) {
  console.error(`WARNING: ${BASE_URL} is not the sandbox URL. Bookings on the live environment are real and chargeable.`);
}

const HEADERS = {"X-API-Key": API_KEY, "Content-Type": "application/json"};
const arrival = new Date(Date.now() + DAYS_AHEAD * 86400000);
const ARRIVAL_DATE = arrival.toISOString().slice(0, 10);
const INTERNAL_REFERENCE = "TEST-" + new Date().toISOString().replace(/[-:T]/g, "").slice(0, 14);

async function post(path, body) {
  const res = await fetch(`${BASE_URL}${path}`, {
    method: "POST",
    headers: HEADERS,
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(150000),
  });
  const text = await res.text();
  let data;
  try { data = JSON.parse(text); } catch { data = {raw: text}; }
  if (res.status >= 400) {
    console.error(`HTTP ${res.status} from ${path}:`, data);
    process.exit(1);
  }
  return data;
}

console.log("Health:", await (await fetch(`${BASE_URL}/health`)).json());

// 1. Search: airport arrival at Mumbai (BOM) to a hotel.
const search = await post("/v1/search", {
  transfer_type: "airport",
  iata: "BOM",
  source_type: "air",
  place: {lat: 18.9217, lng: 72.8332, name: "The Taj Mahal Palace",
          address: "Apollo Bunder, Colaba, Mumbai 400001"},
  arrival_date: ARRIVAL_DATE,
  arrival_time: "10:30",
  adults: 2,
  currency: "INR",
});
const offers = (search.offers || []).filter((o) => o.direction === "arrival" || o.direction == null);
if (offers.length === 0) {
  console.error("No offers returned. errors[]:", search.errors);
  process.exit(1);
}
const offer = offers[0]; // offers are sorted cheapest first
console.log("1. Search:  ", offer.provider);

// 2. Recheck the offer right before booking.
const recheck = await post("/v1/transfer/recheck", {provider_context: {
  provider: offer.provider,
  rate_key: offer.rate_key,
  offer_token: offer.offer_token,
}});
if (!recheck.available) {
  console.error("Offer no longer available:", recheck.error);
  process.exit(1);
}
console.log(`2. Recheck:  available, price ${recheck.total_price} ${recheck.currency}, price_changed=${recheck.price_changed}`);

// 3. Book with the recheck's offer_token and obviously fake traveller data.
const book = await post("/v1/transfer/book", {
  provider_context: {
    provider: offer.provider,
    rate_key: offer.rate_key,
    offer_token: recheck.offer_token,
  },
  travellers: [{
    title: "Ms", first_name: "Jane", last_name: "Doe", is_lead: true,
    email: "jane.doe@example.com", phone: "+442079460000", phone_country_code: "GB",
  }],
  internal_reference: INTERNAL_REFERENCE,
  flight_info: {airline: "AI", flight_number: "AI101", flight_datetime: `${ARRIVAL_DATE}T09:30`},
});
console.log(`3. Book:     status=${book.status} ref=${INTERNAL_REFERENCE}`);
const supplierReference = book.supplier_reference;
if (!supplierReference) {
  console.error(`No supplier_reference in the book response: status=${book.status}`, book.error);
  process.exit(1);
}

const refBody = {
  provider_context: {provider: supplierReference.provider},
  supplier_reference: supplierReference, // send it back unchanged
};

// 4. Booking details.
const details = await post("/v1/transfer/booking-details", refBody);
console.log(`4. Details:  booking status=${details.booking_details?.booking?.status}`);

// 5. Cancel the test booking. Always cancel sandbox bookings you create.
const cancel = await post("/v1/transfer/cancel", {...refBody, reason: "Sandbox test"});
console.log(`5. Cancel:   status=${cancel.status} refund=${cancel.refund_amount} ${cancel.currency}`);
