# Decisions

One entry per choice: what we chose, why, and what we gave up. New entries go at
the bottom.

## 1. Rails and Postgres

- **Chose:** Rails with a Postgres database.
- **Why:** Postgres gives us row locks and transactions, which this project depends
  on. Rails makes both easy to use, and is what many online stores are built with.
- **Gave up:** A faster language. The slow part here is waiting for payments, not
  running code.

## 2. Keep the scope small

- **Chose:** No AWS, user accounts, multiple stores or merchant payouts.
- **Why:** The project is about staying correct under load and payment failures,
  and it has to fit in 3-4 weeks.
- **Gave up:** Some features a real store would need.

## 3. Use a fake payment provider

- **Chose:** Our own fake provider that sometimes fails or times out.
- **Why:** We can cause failures on purpose, so we can test and demo them.
- **Gave up:** Experience with a real provider's API.

## 4. Reserve first, then charge with no lock held

- **Chose:** Hold the lock only while reserving stock, and charge afterwards.
- **Why:** Holding it during a 10-second payment would make 100 sales take about
  17 minutes, because buyers would pay one at a time.
- **Gave up:** Simplicity. We now have to handle pending orders that get stuck.

## 5. One stock number per product

- **Chose:** One row per product with a stock count.
- **Why:** It is the simplest place to start.
- **Gave up:** One row per item, which would let buyers lock different items at
  the same time. We can compare the two later.

## 6. Put safety rules in the database as well

- **Chose:** Database checks, such as "stock is never below 0".
- **Why:** If our code has a bug, the database still refuses the bad data.
- **Gave up:** Changing a rule later needs a migration.

## 7. Leave an order pending when we do not know

- **Chose:** After 3 timeouts, keep the order pending and its item reserved.
- **Why:** Calling it failed could resell an item that the buyer already paid for.
- **Gave up:** A quick answer for that buyer. The background worker must finish it.

## 8. A double-entry ledger that is only added to

- **Chose:** Two lines per money movement. Refunds add new lines.
- **Why:** We keep the full history, and one-sided mistakes show up in the totals.
- **Gave up:** Simplicity. A single "amount paid" column would be less to build.

## 9. A refunded item does not go back on sale

- **Chose:** Refunds return the money only. Stock does not change.
- **Why:** The buyer may still have the item, and it may be damaged. It also keeps
  the demo's "exactly 100 sold" easy to check.
- **Gave up:** Reselling returned items automatically.

## 10. A checkout key made when the page loads

- **Chose:** A hidden random key in the Buy form, unique for each order.
- **Why:** A repeat click sends the same key, so it cannot make a second order.
  In a URL, the key could be shared with someone else by accident.
- **Gave up:** Someone who opens the page in two tabs can still buy twice. That may
  be what they want.

## 11. Stock and locks per size

- **Chose:** Each size is its own row with its own stock. This replaces decision 5.
- **Why:** Shoppers buy a size, and people buying different sizes do not wait for
  each other.
- **Gave up:** One simple number for the whole product.

## 12. "Held" and "pending" are different statuses

- **Chose:** An order is held while the buyer fills in the form, and pending once we
  may have charged them.
- **Why:** It tells us what is safe to cancel. A held order can expire; a pending one
  cannot, because the buyer may have paid.
- **Gave up:** Fewer statuses to understand.
