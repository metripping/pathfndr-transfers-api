#!/usr/bin/env bash
# TransferPlatform API quickstart (curl + jq)
#
# Runs the full sandbox flow: search -> recheck -> book -> booking details -> cancel.
# The sandbox only reaches the providers' test systems: nothing is charged and no real ride is booked.
#
# Usage:
#   export TP_API_KEY="tp_test_..."          # your sandbox key, never commit it
#   bash quickstart/curl.sh
#
# Optional: TP_BASE_URL (default https://transfers-sandbox.pathfndr.io), TP_DAYS_AHEAD (default 30).
set -euo pipefail

: "${TP_API_KEY:?Set TP_API_KEY to your sandbox key (tp_test_...)}"
BASE_URL="${TP_BASE_URL:-https://transfers-sandbox.pathfndr.io}"
BASE_URL="${BASE_URL%/}"
DAYS_AHEAD="${TP_DAYS_AHEAD:-30}"

command -v jq >/dev/null || { echo "jq is required (https://jqlang.github.io/jq/)" >&2; exit 1; }

if [[ "$BASE_URL" != "https://transfers-sandbox.pathfndr.io" ]]; then
  echo "WARNING: $BASE_URL is not the sandbox URL. Bookings on the live environment are real and chargeable." >&2
fi

# Pickup 30 days from today, so the date is always in the future.
if ARRIVAL_DATE="$(date -u -d "+${DAYS_AHEAD} days" +%F 2>/dev/null)"; then :; else
  ARRIVAL_DATE="$(date -u -v+"${DAYS_AHEAD}"d +%F)"   # macOS / BSD date
fi
INTERNAL_REFERENCE="TEST-$(date -u +%Y%m%d%H%M%S)"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# POST a JSON body from a file; writes the response body to $3 and fails on HTTP >= 400.
post() {
  local path="$1" body_file="$2" out_file="$3" code
  code="$(curl -sS -X POST "$BASE_URL$path" \
    -H "X-API-Key: $TP_API_KEY" -H "Content-Type: application/json" \
    --max-time 150 --data-binary @"$body_file" -o "$out_file" -w '%{http_code}')"
  if [[ "$code" -ge 400 ]]; then
    echo "HTTP $code from $path:" >&2
    jq . "$out_file" >&2 || cat "$out_file" >&2
    exit 1
  fi
}

echo "Health: $(curl -sS "$BASE_URL/health")"

# 1. Search: airport arrival at Mumbai (BOM) to a hotel.
jq -n --arg d "$ARRIVAL_DATE" '{
  transfer_type: "airport",
  iata: "BOM",
  source_type: "air",
  place: {lat: 18.9217, lng: 72.8332, name: "The Taj Mahal Palace",
          address: "Apollo Bunder, Colaba, Mumbai 400001"},
  arrival_date: $d,
  arrival_time: "10:30",
  adults: 2,
  currency: "INR"
}' > "$WORK/search-request.json"
post /v1/search "$WORK/search-request.json" "$WORK/search.json"

# Take the cheapest arrival offer (offers are sorted cheapest first).
jq '[.offers[] | select(.direction == "arrival" or .direction == null)][0]
    | {provider, rate_key, offer_token}' "$WORK/search.json" > "$WORK/offer.json"
if [[ "$(jq -r '.provider // empty' "$WORK/offer.json")" == "" ]]; then
  echo "No offers returned. errors[]:" >&2
  jq '.errors' "$WORK/search.json" >&2
  exit 1
fi
echo "1. Search:   $(jq -r '.provider' "$WORK/offer.json")"

# 2. Recheck the offer right before booking.
jq '{provider_context: .}' "$WORK/offer.json" > "$WORK/recheck-request.json"
post /v1/transfer/recheck "$WORK/recheck-request.json" "$WORK/recheck.json"
if [[ "$(jq -r '.available' "$WORK/recheck.json")" != "true" ]]; then
  echo "Offer no longer available:" >&2; jq '.error' "$WORK/recheck.json" >&2; exit 1
fi
echo "2. Recheck:  available, price $(jq -r '"\(.total_price) \(.currency)"' "$WORK/recheck.json"), price_changed=$(jq -r '.price_changed' "$WORK/recheck.json")"

# 3. Book with the recheck's offer_token and obviously fake traveller data.
jq -n --slurpfile o "$WORK/offer.json" --slurpfile r "$WORK/recheck.json" \
  --arg d "$ARRIVAL_DATE" --arg ref "$INTERNAL_REFERENCE" '{
  provider_context: {provider: $o[0].provider, rate_key: $o[0].rate_key,
                     offer_token: $r[0].offer_token},
  travellers: [{title: "Ms", first_name: "Jane", last_name: "Doe", is_lead: true,
                email: "jane.doe@example.com", phone: "+442079460000",
                phone_country_code: "GB"}],
  internal_reference: $ref,
  flight_info: {airline: "AI", flight_number: "AI101", flight_datetime: ($d + "T09:30")}
}' > "$WORK/book-request.json"
post /v1/transfer/book "$WORK/book-request.json" "$WORK/book.json"
BOOK_STATUS="$(jq -r '.status' "$WORK/book.json")"
echo "3. Book:     status=$BOOK_STATUS ref=$INTERNAL_REFERENCE"

if [[ "$(jq -r '.supplier_reference // empty' "$WORK/book.json")" == "" ]]; then
  echo "No supplier_reference in the book response; nothing to read or cancel." >&2
  jq '{status, error}' "$WORK/book.json" >&2
  exit 1
fi

# 4. Booking details (send the whole supplier_reference unchanged).
jq '{provider_context: {provider: .supplier_reference.provider}, supplier_reference}' \
  "$WORK/book.json" > "$WORK/details-request.json"
post /v1/transfer/booking-details "$WORK/details-request.json" "$WORK/details.json"
echo "4. Details:  booking status=$(jq -r '.booking_details.booking.status // "n/a"' "$WORK/details.json")"

# 5. Cancel the test booking. Always cancel sandbox bookings you create.
jq '{provider_context: {provider: .supplier_reference.provider},
     supplier_reference, reason: "Sandbox test"}' \
  "$WORK/book.json" > "$WORK/cancel-request.json"
post /v1/transfer/cancel "$WORK/cancel-request.json" "$WORK/cancel.json"
echo "5. Cancel:   $(jq -r '"status=\(.status) refund=\(.refund_amount) \(.currency)"' "$WORK/cancel.json")"
