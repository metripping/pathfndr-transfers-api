# TransferPlatform API (Relay by Pathfndr)

[![Run in Postman](https://run.pstmn.io/button.svg)](https://www.postman.com/pathfndr/pathfndr-relay-api)

Try every endpoint in our public Postman workspace. Get a sandbox key by emailing sales@pathfndr.io

OpenAPI specification, Postman collection and quickstart samples for the **TransferPlatform API**, Pathfndr's
standalone ground transportation API ([Relay](https://www.pathfndr.io/products/relay?utm_source=github&utm_medium=repo&utm_campaign=relay-api)).

> **Want to sell transfers on your own site or app?** [Pathfndr Relay](https://www.pathfndr.io/products/relay?utm_source=github&utm_medium=repo&utm_campaign=relay-api) gives you airport, city and intercity
> transfer supply through one API, with Pathfndr's API credentials or your own. [See Relay](https://www.pathfndr.io/products/relay?utm_source=github&utm_medium=repo&utm_campaign=relay-api) or
> [talk to us](mailto:sales@pathfndr.io).

The API is one REST/JSON interface for private ground transport:

* **Airport transfers**: airport to hotel or address, and back (arrival and departure).
* **Point-to-point transfers**: between two addresses, one way or round trip.
* **Hourly chauffeur hire**: a car and driver for a number of hours.

One search queries every transport provider enabled for your account and returns a single list of offers, cheapest
first. You then recheck, book, read and cancel bookings through the same calls, whichever provider fulfils the ride.

**Full documentation:** https://docs.transfers.pathfndr.io

## Endpoints

| Method | Path | What it does |
|---|---|---|
| `POST` | `/v1/search` | Search offers for an airport, point-to-point or hourly transfer |
| `POST` | `/v1/transfer/recheck` | Confirm availability and the current price of an offer |
| `POST` | `/v1/transfer/book` | Book an offer (idempotent per `internal_reference`) |
| `POST` | `/v1/transfer/booking-details` | Read a booking: status, trip, driver, cancellation policy |
| `POST` | `/v1/transfer/cancel` | Cancel a booking |
| `GET` | `/v1/account/balance` | Wallet balance for your account |
| `GET` | `/health` | Liveness check (no API key) |

`POST /v1/transfer/voucher` still works but is deprecated: it is an alias of booking details.

Authentication: send your API key in the `X-API-Key` header on every request except `GET /health`.

## Environments

| | Sandbox | Live |
|---|---|---|
| Base URL | `https://transfers-sandbox.pathfndr.io` | `https://transfers.pathfndr.io` |
| API key prefix | `tp_test_` | `tp_live_` |
| Rate limit | 60 requests/min per API key (burst 10) | 600 requests/min per API key (burst 100) |
| Bookings | Test bookings only: no real ride, nothing is charged | Real, chargeable bookings |

A key only works in its own environment. **Always cancel the test bookings you create in the sandbox.**

## Quickstart (about 5 minutes)

The samples in [`quickstart/`](quickstart/) run the whole flow in the sandbox: search, recheck, book, booking
details, cancel. They read your key from `TP_API_KEY` and default to the sandbox base URL.

```bash
export TP_API_KEY="tp_test_..."     # your sandbox key; never commit it

# curl (needs jq)
bash quickstart/curl.sh

# Python (needs requests)
pip install requests
python3 quickstart/quickstart.py

# Node.js 18+ (no dependencies)
node quickstart/quickstart.mjs
```

Each sample searches an airport arrival at Mumbai (`BOM`), books the cheapest offer for a fake traveller
(Jane Doe, `jane.doe@example.com`, +44 20 7946 0000) with a pickup date 30 days from today, and cancels the
booking at the end.

Step-by-step guide: https://docs.transfers.pathfndr.io/quickstart

## What's in this repository

| Path | Contents |
|---|---|
| [`openapi.yaml`](openapi.yaml) | OpenAPI 3.1 specification (API `v1`), the same file as the [docs download](https://docs.transfers.pathfndr.io/downloads/openapi.yaml) |
| [`postman/`](postman/) | Postman collection plus sandbox and live environments (key values empty), and setup notes |
| [`examples/`](examples/) | Illustrative request and response bodies for each transfer type and step, with identifiers and personal data replaced |
| [`quickstart/`](quickstart/) | Runnable quickstart samples in curl, Python and Node.js |

Generate a client from the spec, for example TypeScript types:

```bash
npx openapi-typescript ./openapi.yaml -o transferplatform.d.ts
```

## Get a sandbox key

Sandbox and live keys are issued by Pathfndr. Ask your Pathfndr account manager, or write to
[sales@pathfndr.io](mailto:sales@pathfndr.io). See [Support](https://docs.transfers.pathfndr.io/support).
Keep your key in a secrets manager, never in code, logs or a public repository.

## About Pathfndr

[Pathfndr](https://www.pathfndr.io/?utm_source=github&utm_medium=repo&utm_campaign=relay-api) is the AI operating system for travel
businesses. It helps travel agencies, tour operators, DMCs and MICE teams attract, plan, quote, book and care for every
trip. Relay is the standalone transfers API. It uses the same airport, city and intercity transfer supply that powers
Pathfndr Constellation and Fabric, and you can integrate it with Pathfndr's API credentials or your own.

* **Relay product page:** https://www.pathfndr.io/products/relay?utm_source=github&utm_medium=repo&utm_campaign=relay-api
* **API documentation:** https://docs.transfers.pathfndr.io
* **Get access:** your Pathfndr account manager, or [sales@pathfndr.io](mailto:sales@pathfndr.io)

## License

The files in this repository (specification, Postman files, examples and sample code) are released under the
[MIT License](LICENSE). Using the TransferPlatform API itself requires an API key from Pathfndr and is governed by your
agreement with Pathfndr.
