# TabLink — invoice tabs with on-chain escrow for Gno.land

**Share a tab. Get paid in GNOT. Escrow holds the money until the tab is fully paid.**

TabLink is a Gno realm built for the **Gnome Tavern Hackathon** (DoraHacks) on the
Onyx testnet (`onyx-1`). A seller creates an invoice — item, amount in ugnot,
expiry, optional designated buyer — and shares its link. The buyer pays in one
or several instalments; every payment sits in realm escrow. The tab flips to
**PAID** only when the full amount has actually arrived, and only then can the
seller release the funds. If a tab expires before it is fully paid, each payer
claims their own contribution back.

- **Realm:** `gno.land/r/g1ys4gxf9eczza60wxvq9vezawg49l4x6hfpmp2k/tablink`
- **Live page:** https://onyx.testnets.gno.land/r/g1ys4gxf9eczza60wxvq9vezawg49l4x6hfpmp2k/tablink
- **Chain:** Onyx testnet, chain id `onyx-1`, RPC `https://rpc.onyx.testnets.gno.land:443`
- **Team:** NEXORA INTELLIGENCE (takumi / gempal007)

## Live proof on Onyx (16 Dec 2026)

Package passed the approvals oracle and is live at the realm page above.
End-to-end demo, invoice #1 "2x coffee - TabLink demo", 0.5 GNOT:

| Step | Height | Tx hash |
|---|---|---|
| Deploy (`addpkg`) | 1889095 | `hnoDBFPCzRVXzm/NlOEIOTAr26sMl14C4e/cVjE+/D8=` |
| `CreateInvoice` 0.5 GNOT | 1889111 | `dqyg+nMNyC848zRcmCKFrEbVcJJaqxk5T4S5c6j8v90=` |
| `Pay` 0.2 GNOT (partial, escrow) | 1889113 | `mIHQJlOYq2FeozGQB19jlQoXWL1EYDB9O00Os5ifCY8=` |
| `Pay` 0.3 GNOT → PAID | 1889115 | `MVo0HSMf3HmaSMy//QmiPSFrlJxnisN00wLKwLBZ4xE=` |
| `Release` escrow to seller | 1889117 | `av01pQawnSoL2Xy/4NFB9M3F7ZiR+5Pn7nVEAaBzu30=` |

Board after demo: `invoices=1 paid=1 escrow=0ugnot released=500000ugnot`, invoice #1 `RELEASED`.

## Why

Freelancers and small sellers in chat-based commerce still send a wallet address
and hope. TabLink turns that into a checkable object: a tab with an amount, a
deadline, a payer rule, and a status anyone can verify on-chain — the same
invoice-link pattern as our InvoiceLink / Stellar402, rebuilt natively as a Gno
realm with real escrow instead of payment detection.

## How it works

| Step | Call | Who | Result |
|---|---|---|---|
| 1. Open tab | `CreateInvoice(item, amountUgnot, expirySeconds, buyer)` | seller | invoice `OPEN`, share `invoice/<id>` |
| 2. Pay | `Pay(id)` + `-send <ugnot>` | buyer (or anyone, if not designated) | partial payments accumulate in escrow |
| 3. Fully paid | — | realm | status `PAID` exactly at full amount |
| 4. Release | `Release(id)` | seller | escrow sent to seller, status `RELEASED` |
| 5a. Expired unpaid | `Refund(id)` | each payer | own contribution returned, status `REFUNDED` when complete |
| 5b. Mistake | `Cancel(id)` | seller | only while untouched, status `CANCELLED` |

Safety rules enforced in the realm:

- Payment functions accept **direct user calls only** (`cur.Previous().IsUserCall()`),
  so no intermediate realm can fake the payment envelope.
- **Overpayment aborts** — a tab can never collect more than its amount.
- Seller cannot pay their own tab; designated-buyer tabs reject other payers.
- No payment after expiry; no release before full payment; no double
  release/refund (status/contribution flips before coins move).
- Item text is markdown-escaped in `Render`, so titles cannot inject page structure.
- Amounts in ugnot (1 GNOT = 1,000,000 ugnot), sanity-capped; expiry 60s–30d.

Read-only: `GetInvoice(id)`, `Stats()`, and `Render(path)` pages —
board at the realm root, `invoice/<id>` detail, `help` flow.

## Test locally

Requires Gno v1.8.1 (`gno`, `gnokey`) and a matching source tree for `GNOROOT`:

```sh
git clone --depth 1 --branch v1.8.1 https://github.com/gnolang/gno.git ~/gno-src
export GNOROOT=~/gno-src
cd realm
gno fmt -w .
gno lint .
gno test -v .   # 9 tests: full flow, partials, overpay, designated buyer,
                # guards, expiry refunds, cancel rules, validation, Render
```

## Deploy / use on Onyx

```sh
export RPC=https://rpc.onyx.testnets.gno.land:443
gnokey add tablink                 # then fund it at https://faucet.gno.land (Onyx)
gnokey maketx addpkg \
  -pkgpath gno.land/r/<your-g1-address>/tablink -pkgdir realm \
  -gas-fee 3000000ugnot -gas-wanted 120000000 -max-deposit 20000000ugnot \
  -chainid onyx-1 -remote $RPC -broadcast tablink

# Seller opens a 0.5 GNOT tab, anyone may pay, expires in 1 day:
gnokey maketx call -pkgpath gno.land/r/g1ys4gxf9eczza60wxvq9vezawg49l4x6hfpmp2k/tablink \
  -func CreateInvoice -args "2x coffee" -args 500000 -args 86400 -args "" \
  -gas-fee 100000ugnot -gas-wanted 10000000 -chainid onyx-1 -remote $RPC -broadcast <key>

# Buyer pays it:
gnokey maketx call -pkgpath gno.land/r/g1ys4gxf9eczza60wxvq9vezawg49l4x6hfpmp2k/tablink \
  -func Pay -args 1 -send 500000ugnot \
  -gas-fee 100000ugnot -gas-wanted 10000000 -chainid onyx-1 -remote $RPC -broadcast <key>

# Seller releases the escrow:
gnokey maketx call -pkgpath gno.land/r/g1ys4gxf9eczza60wxvq9vezawg49l4x6hfpmp2k/tablink \
  -func Release -args 1 \
  -gas-fee 100000ugnot -gas-wanted 10000000 -chainid onyx-1 -remote $RPC -broadcast <key>
```

`scripts/demo.sh` runs the full create → partial pay → pay → release flow and an
expiry-refund flow against Onyx with two funded keys. `web/index.html` is a
static landing page that reads the live board from the Onyx RPC (`vm/qrender`).

## Layout

```
realm/    tablink.gno (state machine + escrow), render.gno (gnoweb pages),
          tablink_test.gno (9 tests), gnomod.toml, README.md
web/      index.html — static landing + live board reader
scripts/  demo.sh — end-to-end Onyx demo with two keys
```

## Honest limits

Testnet demo: do not send real funds. Escrow release trusts the seller to
deliver after payment (no delivery proof/dispute layer yet); a buyer-confirm or
timelock-release step is the natural next iteration. Retention/mainnet plans
depend on hackathon results.

MIT license. Built by NEXORA INTELLIGENCE for Gnome Tavern (deadline 18 Dec 2026).
