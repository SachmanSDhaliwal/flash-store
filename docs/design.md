# Design

This grows as we go. A section is filled in only after we have worked through
the idea in a lesson.

## What must always be true

1. We never sell more items than we have.
2. No buyer is charged twice for the same order.
3. A payment failure or timeout never leaves an order stuck forever.
4. The ledger always balances: total debits equal total credits.

## The demo that proves it

500 buyers go after 100 items while the payment provider sometimes fails.
Afterwards, exactly 100 items are sold and all four rules above hold.

## Parts

| Part | Job | Status |
| --- | --- | --- |
| Products | What is for sale, and the stock of each size | Built |
| Orders | One buyer's purchase and what state it is in | Built |
| Stock reservation | Hold an item for a buyer | Reserving is built (`Variant#reserve`) |
| Fake payment provider | Charge money; sometimes fail or time out | Built (`FakePaymentProvider`) |
| Safe retries | Try again without charging twice | Built (`Order#pay_with`) |
| Ledger | Double-entry record of every money movement | Built (`LedgerEntry`) |
| Refunds | Return money and record it in the ledger | Built (`Order#refund_with`) |
| Background worker | Find stuck orders and resolve them | Built (`ResolveStuckOrdersJob`) |
| Pages | Shop, check out, and watch behind the scenes | Built |

## Tables

- **products:** `name`, `price_cents`
- **variants:** `product_id`, `size`, `stock`. One row per size, so each size has its
  own lock.
- **orders:** `variant_id`, `buyer_name`, `email`, `price_cents`, `status`,
  `held_until`, `checkout_key`, `token`

Money is stored in whole cents. An order keeps its own copy of the price, so a
later price change does not affect refunds.

The database itself refuses negative stock, prices of zero or less, unknown
statuses, and charging an order that has no buyer name.

## Order statuses

| Status | Meaning | Item |
| --- | --- | --- |
| held | Set aside for 5 minutes. Nobody has tried to charge the buyer. | Taken |
| pending | We may have charged the buyer, but do not know yet. | Taken |
| paid | Charged. | Taken |
| failed | Card declined, not charged. | Back on sale |
| expired | Time ran out or the buyer gave up, not charged. | Back on sale |
| refunding, refunded | Money is going back, or has gone back. | Taken |

A held order can expire. A pending order never can, because the buyer may have paid.

## Stock reservation

1. Lock the size's row, then read the stock.
2. If the stock is 0, tell the buyer it sold out. No order, no charge.
3. Otherwise lower the stock by 1 and create a "held" order.
4. Release the lock. The buyer fills in the checkout page with no lock held.
5. When they pay, the order becomes "pending" and a background job charges them.
6. Paid: the order becomes "paid". Declined: it becomes "failed" and the stock goes
   up by 1.

Paying and expiring both lock the order first and check its status, so only one of
them can win.

## Payments

A timeout does not mean a payment failed. It means we do not know. The request
may have been lost (not charged) or only the reply (charged).

Every charge carries an idempotency key. If the provider has seen the key before,
it returns the first result and does not charge again.

The key is `order-<id>`, and every retry for an order uses the same one. We try
up to 3 times. If all 3 time out, the order stays "pending" and keeps its item,
because the buyer may have been charged.

Every try is written to `payment_tries`, and the order page shows them. The provider's
reply says when it had already handled a key, so the buyer can see that they were
charged once.

The provider keeps its own records in `provider_charges`. The store must not read
that table (only `SaleReport` does, to check our work), because a real provider's records would be out of reach.

## Refunds

1. A paid order becomes "refunding".
2. Ask the provider for the refund, with the key `refund-<id>`. Retry as for payments.
3. When it works, the order becomes "refunded" and the ledger gets two new lines.

If every try times out, the order stays "refunding" and the worker finishes it.
The item does not go back on sale.

## Background worker

Two jobs run every minute:

- `ResolveStuckOrdersJob` finds orders that have been pending or refunding for over a
  minute and sends the same request again with the same key. If the buyer was already
  charged, the provider returns that result. If not, they are charged now, once.
- `ReleaseExpiredHoldsJob` puts items back on sale when a hold runs out. Opening the
  order page after that time does the same, so nobody waits for the job.

In development the jobs run inside `bin/rails server`, using the same scheduler
(Solid Queue) as production.

## Ledger

Every money movement is written as two lines, so total debits equal total credits.

| Event | Debit | Credit |
| --- | --- | --- |
| Sale | cash | sales |
| Refund | sales | cash |

The sale lines are saved together with the "paid" status, or not at all. The
database refuses a second copy of the same sale or refund. Rails refuses to change
or delete a saved line, but someone using the database directly still could.

`LedgerEntry.balanced?` checks the totals. The tests also compare the ledger's
cash with what the provider charged.

## Pages and demo

- `/` is the product page, with sizes.
- `/orders/<token>` is the checkout page while the item is held, then the order's
  status page. The token is random, so nobody can guess another person's order.
- `/race` sends the same 500 buyers to two pretend shops, one without the lock. It uses
  its own tables (`Race`, `RaceLane`) and never touches the real checkout. The time
  between reading and writing the stock is stretched to 20 ms in both shops.
- `/dashboard` shows all 100 items, order counts and four checks. Shoppers have no link
  to it, but it has no password. A real store would need one.
- `bin/rails demo` deletes all orders, then runs 500 buyers (20 at a time) against a
  provider where half of all tries time out, then 10 refunds.

`SaleReport` runs the checks. It is the one place that reads the provider's records,
standing in for the statement a real provider would send.

Known gap: without accounts, one person can reload the page and hold several items at
once. A real store would limit this.

## Repeat clicks on Check out

Each time the product page loads, it puts a new random `checkout_key` in the form.
Submitting that form twice sends the same key, so the buyer gets the order they
already have. Loading the page again gives a new key, so they can buy another.

The checkout key stops duplicate orders. The payment key stops duplicate charges
for one order.

## Not in scope

AWS, user accounts, multiple stores, merchant payouts.
