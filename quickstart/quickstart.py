#!/usr/bin/env python3
"""TransferPlatform API quickstart (Python, uses `requests`).

Runs the full sandbox flow: search -> recheck -> book -> booking details -> cancel.
The sandbox only reaches the providers' test systems: nothing is charged and no real ride is booked.

Usage:
    pip install requests
    export TP_API_KEY="tp_test_..."          # your sandbox key, never commit it
    python3 quickstart/quickstart.py

Optional: TP_BASE_URL (default https://transfers-sandbox.pathfndr.io), TP_DAYS_AHEAD (default 30).
"""
import datetime as dt
import os
import sys

import requests

SANDBOX_URL = "https://transfers-sandbox.pathfndr.io"
API_KEY = os.environ.get("TP_API_KEY")
BASE_URL = os.environ.get("TP_BASE_URL", SANDBOX_URL).rstrip("/")
DAYS_AHEAD = int(os.environ.get("TP_DAYS_AHEAD", "30"))

if not API_KEY:
    sys.exit("Set TP_API_KEY to your sandbox key (tp_test_...).")
if BASE_URL != SANDBOX_URL:
    print(f"WARNING: {BASE_URL} is not the sandbox URL. Bookings on the live environment are real and chargeable.",
          file=sys.stderr)

HEADERS = {"X-API-Key": API_KEY, "Content-Type": "application/json"}
ARRIVAL_DATE = (dt.date.today() + dt.timedelta(days=DAYS_AHEAD)).isoformat()
INTERNAL_REFERENCE = "TEST-" + dt.datetime.now(dt.timezone.utc).strftime("%Y%m%d%H%M%S")


def post(path, body):
    res = requests.post(f"{BASE_URL}{path}", json=body, headers=HEADERS, timeout=150)
    try:
        data = res.json()
    except ValueError:
        data = {"raw": res.text}
    if res.status_code >= 400:
        sys.exit(f"HTTP {res.status_code} from {path}: {data}")
    return data


print("Health:", requests.get(f"{BASE_URL}/health", timeout=10).json())

# 1. Search: airport arrival at Mumbai (BOM) to a hotel.
search = post("/v1/search", {
    "transfer_type": "airport",
    "iata": "BOM",
    "source_type": "air",
    "place": {"lat": 18.9217, "lng": 72.8332, "name": "The Taj Mahal Palace",
              "address": "Apollo Bunder, Colaba, Mumbai 400001"},
    "arrival_date": ARRIVAL_DATE,
    "arrival_time": "10:30",
    "adults": 2,
    "currency": "INR",
})
offers = [o for o in search.get("offers", []) if o.get("direction") in ("arrival", None)]
if not offers:
    sys.exit(f"No offers returned. errors[]: {search.get('errors')}")
offer = offers[0]  # offers are sorted cheapest first
print("1. Search:  ", offer["provider"])

# 2. Recheck the offer right before booking.
recheck = post("/v1/transfer/recheck", {"provider_context": {
    "provider": offer["provider"],
    "rate_key": offer["rate_key"],
    "offer_token": offer["offer_token"],
}})
if not recheck.get("available"):
    sys.exit(f"Offer no longer available: {recheck.get('error')}")
print(f"2. Recheck:  available, price {recheck['total_price']} {recheck['currency']}, "
      f"price_changed={recheck.get('price_changed')}")

# 3. Book with the recheck's offer_token and obviously fake traveller data.
book = post("/v1/transfer/book", {
    "provider_context": {
        "provider": offer["provider"],
        "rate_key": offer["rate_key"],
        "offer_token": recheck["offer_token"],
    },
    "travellers": [{
        "title": "Ms", "first_name": "Jane", "last_name": "Doe", "is_lead": True,
        "email": "jane.doe@example.com", "phone": "+442079460000", "phone_country_code": "GB",
    }],
    "internal_reference": INTERNAL_REFERENCE,
    "flight_info": {"airline": "AI", "flight_number": "AI101", "flight_datetime": f"{ARRIVAL_DATE}T09:30"},
})
print(f"3. Book:     status={book.get('status')} ref={INTERNAL_REFERENCE}")
supplier_reference = book.get("supplier_reference")
if not supplier_reference:
    sys.exit(f"No supplier_reference in the book response: status={book.get('status')} error={book.get('error')}")

ref_body = {
    "provider_context": {"provider": supplier_reference["provider"]},
    "supplier_reference": supplier_reference,  # send it back unchanged
}

# 4. Booking details.
details = post("/v1/transfer/booking-details", ref_body)
status = ((details.get("booking_details") or {}).get("booking") or {}).get("status")
print(f"4. Details:  booking status={status}")

# 5. Cancel the test booking. Always cancel sandbox bookings you create.
cancel = post("/v1/transfer/cancel", {**ref_body, "reason": "Sandbox test"})
print(f"5. Cancel:   status={cancel.get('status')} refund={cancel.get('refund_amount')} {cancel.get('currency')}")
