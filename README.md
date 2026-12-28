# Flash Store

500 people rush to buy 100 hoodies, and some of their payments fail halfway through.
This store sells exactly 100, charges nobody twice, and can account for every dollar.

[![Two shops get the same 500 buyers. Without the lock, one sells 353 hoodies. With it, the other sells exactly 100.](docs/images/race.gif)](docs/flash-store-demo.mp4)

**[Watch the full demo](docs/flash-store-demo.mp4)** (83 seconds, no sound)

It is a small Rails and Postgres app about the hard part of a flash sale: staying
correct when many people buy at once and payments go wrong. The product is made up and
no real money moves.

## The problems it solves

| Problem | What the store does |
| --- | --- |
| Two people buy the last one at the same moment | Locks that size's row before reading the stock |
| A slow payment holds up everyone else | Reserves the item first, then charges with no lock held |
| The payment times out, so we don't know if it worked | Tries again with the same idempotency key, so the buyer is charged at most once |
| It still times out | Keeps the order pending, and a background job finishes it later |
| Someone double-clicks "Check out" | A key made when the page loads turns repeat clicks into one order |
| Someone holds an item and leaves | The hold ends after 5 minutes and the item goes back on sale |
| The books might be wrong | A double-entry ledger, checked against the payment provider's own records |

The clip above is from the app's "With and without the lock" page. Both shops run the
same steps and get the same buyers. The only difference is the lock.

## Run it

You need Ruby 4.1 and a running Postgres.

```
bin/setup --skip-server
bin/rails server
```

- Store: http://localhost:3000
- Dashboard: http://localhost:3000/dashboard
- With and without the lock: http://localhost:3000/race

To see the rush, open the dashboard and run this in a second terminal. It deletes any
existing orders first.

```
bin/rails demo
```

It sends 500 buyers, 20 at a time, to a pretend payment provider where half of all tries
time out.

![The dashboard after the demo: all 100 hoodies taken and all four checks passed](docs/images/dashboard.png)

To see one payment go wrong, buy a hoodie with the "Loses connection" card. The provider
charges you but its reply is lost. Within about two minutes, the background job finishes
the order without charging you again. The order page lists every try.

![The product page](docs/images/product.png)

## How an order moves

```
held ──→ pending ──→ paid ──→ refunding ──→ refunded
  └→ expired  └→ failed
```

"Held" means nobody has tried to charge the buyer, so it can expire. "Pending" means they
may have been charged, so it never expires.

## Where to look in the code

- [`app/models/variant.rb`](app/models/variant.rb): the lock and the reservation
- [`app/models/order.rb`](app/models/order.rb): payments, retries and refunds
- [`app/models/ledger_entry.rb`](app/models/ledger_entry.rb): the ledger
- [`app/services/fake_payment_provider.rb`](app/services/fake_payment_provider.rb): the
  provider that fails on purpose
- [`test/models/flash_sale_test.rb`](test/models/flash_sale_test.rb): many buyers at once

The [design](docs/design.md) and the [decisions behind it](docs/decisions.md) are written
up in `docs/`.

## Tests

```
bin/rails test
```

## Limits

- Payments use a pretend provider, not a real one.
- The dashboard has no password.
- There are no accounts, so one person can hold several items by reloading the page.

I built this to learn Rails and system design, with help from Claude Code.
