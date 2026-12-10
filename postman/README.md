# Postman collection

| File | Purpose |
|---|---|
| `TransferPlatform-Partner.postman_collection.json` | All endpoints, one request per transfer type, saved example responses, test scripts that carry ids from step to step |
| `TransferPlatform-Sandbox.postman_environment.json` | Sandbox base URL, `apiKey`, `preferredProvider` |
| `TransferPlatform-Live.postman_environment.json` | Live base URL. **Bookings made with it are real.** |

## Setup

1. Postman → **Import** → select the three files.
2. Select the environment **TransferPlatform Sandbox** and set `apiKey` to your `tp_test_...` key (stored as a
   secret; it is sent as the `X-API-Key` header by the collection's authorisation settings).
3. Optional: set `preferredProvider` to a provider id (a `provider` value from a search response) to carry that
   provider's offer forward. When it is empty, the cheapest offer is used.

## Running the flow

Run the folders in order, one request at a time:

| Step | Request | Stores for the next step |
|---|---|---|
| 1 | One **Search** request (airport, point-to-point or hourly) | `offerProvider`, `offerRateKey`, `offerToken` from one offer (of `preferredProvider` when set, otherwise the cheapest) |
| 2 | **Recheck** | `offerToken` (fresh token for book) |
| 3 | **Book**: the airport request after an airport search, the point-to-point / hourly request otherwise | `bookedProvider`, `supplierReference`; `internalReference` is generated (`TEST-<timestamp>`) |
| 4 | **Booking details** | – |
| 5 | **Cancel**, then **Booking details after cancel** | `cancelResponse` |

* Search dates are set automatically to 30 days from today (return / departure: 33 days).
* In the sandbox, search only returns offers from providers that have a test system, so every offer can be booked
  and cancelled there.
* **Cancel every sandbox booking** you make (step 5).
* Each Book run generates a new `internalReference`. Re-sending a Book request with the same `internalReference`
  returns the original booking (header `Idempotent-Replayed: true`) instead of booking again.
* Every response has an `X-Request-Id` header (Postman: Headers tab). Quote it when you contact us.
* Do not use the Collection Runner on folder 3 with several iterations: each run creates a booking.
* The Console (View → Show Postman Console) shows the offer carried forward and the booking reference.
